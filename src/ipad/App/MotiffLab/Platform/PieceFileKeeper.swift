import Combine
import Foundation

/// Who keeps something of an open piece in music-core in its own time (where the musician is, a recording's sound): asked
/// for what is not kept yet before the piece's file is settled (`PieceFileKeeper.settled`).
@MainActor
protocol PieceWorkKeeping: AnyObject {
    /// Ends once everything of the piece this keeps is in music-core.
    func keepLast() async
    /// The musician's hand is at it now (a stroke is being written), and it is not cut short.
    var isAtWork: Bool { get }
    /// Takes no new work from the musician from here on, or takes it again (`PieceFileKeeper.rest`).
    func rests(_ on: Bool)
}

extension PieceWorkKeeping {
    var isAtWork: Bool { false }
    func rests(_ on: Bool) {}
}

/// The one writer of the open pieces' project files (2.0, the 1.25 breakage test: an app closed with no way to the
/// background lost everything since the piece opened). Every change the musician makes to an open piece (`PieceEdits`)
/// is written to its file at once, with no Save button and no wait for the screen to go; a caller's own
/// `ProjectFiles.save` goes through here too. One file has one write at a time: a write asked for while another runs
/// waits for it, those asked for meanwhile are that same one write, and it takes the piece as it is when it begins, so
/// the last change wins. music-core and the disk work off the main thread; a piece's sound and pages never wait for it.
@MainActor
final class PieceFileKeeper {
    /// How a piece is written to its file, off the main actor; the tests give one that counts.
    typealias Writing = @Sendable (Int32, URL, Date) async throws -> Void

    static let shared = PieceFileKeeper()

    /// A write asked for: of which piece, and its end.
    private struct Write {
        let number: Int
        let piece: Int32
        let task: Task<Void, Error>
    }

    private struct Keeping {
        weak var work: (any PieceWorkKeeping)?
    }

    private let edits: PieceEdits
    private let writing: Writing
    /// The file each open piece's changes go to.
    private var files: [Int32: URL] = [:]
    /// Who else keeps something of each open piece, held weakly: a screen that has gone has kept its last itself.
    private var keepers: [Int32: [Keeping]] = [:]
    /// The last write asked for of each file, and the one of them that has not begun.
    private var last: [URL: Write] = [:]
    private var waiting: [URL: Write] = [:]
    /// How many changes of a piece (`PieceEdits.count`) its last write to begin holds, and its last to end well.
    private var asked: [Int32: Int] = [:]
    private var written: [Int32: Int] = [:]
    private var number = 0
    /// Each open piece's file as it was read, or written from it last.
    private var stamps: [Int32: FileStamp] = [:]

    init(edits: PieceEdits = .shared, writing: Writing? = nil) {
        self.edits = edits
        self.writing = writing ?? { try await PieceFileKeeper.write($0, to: $1, now: $2) }
    }

    /// From here on every change of the open piece goes to its file; to no file for one opened read-only (0026), which
    /// music-core refuses to save, and for one with none. A file belongs to the piece that opened it last. Again for the
    /// same piece changes nothing. `work` is asked for its last before the file is settled.
    func keep(_ piece: OpenPiece, with work: (any PieceWorkKeeping)? = nil) {
        keepers = keepers.mapValues { $0.filter { $0.work != nil } }.filter { !$0.value.isEmpty }
        if let work { keepers[piece.id, default: []].append(Keeping(work: work)) }
        files[piece.id] = nil
        guard let file = piece.file?.standardizedFileURL, !piece.readOnly else { return }
        files = files.filter { $0.value != file }
        files[piece.id] = file
        if stamps[piece.id] == nil { stamps[piece.id] = FileStamp(file) }
    }

    /// Whether the open piece's file is still what the piece was read from or wrote there: nobody else has written it since, nor taken it
    /// away, and no piece opened from it since has it now. One whose changes never went to a file has none to differ from.
    func isOwn(_ piece: Int32) -> Bool {
        guard let file = files[piece] else { return stamps[piece] == nil }
        guard let stamp = stamps[piece], last[file] == nil else { return true }
        return FileStamp(file) == stamp
    }

    /// The piece's file has what its open screens cannot follow (its first notes): nothing more of it is written, and asked for again it
    /// opens anew (`isOwn`).
    func outgrown(_ piece: Int32) {
        guard let file = files.removeValue(forKey: piece), stamps[piece] == nil else { return }
        stamps[piece] = FileStamp(file)
    }

    /// The piece is closed: nothing of it is kept here any more.
    func closed(_ piece: Int32) {
        (files[piece], stamps[piece], keepers[piece]) = (nil, nil, nil)
    }

    /// music-core has made a change to the piece (`PieceEdits`): its file is written, unless a write that began since
    /// the change holds it. A write that fails is made again with the next change, or as the screen goes (`settled`).
    func edited(_ piece: Int32) {
        guard let file = files[piece], asked[piece] ?? 0 != edits.count(of: piece) else { return }
        Task { try? await save(piece, to: file) }
    }

    /// Returns once every change of the piece so far is in its file, what its screens had not asked of music-core yet too
    /// (`PieceWorkKeeping`); a write that failed is made once more. No file is written for a piece whose changes go to none.
    func settled(_ piece: Int32) async {
        for work in works(on: piece) { await work.keepLast() }
        await MusicCore.run {}
        guard let file = files[piece] else { return }
        if waiting[file] != nil || asked[piece] ?? 0 == edits.count(of: piece) { _ = await last[file]?.task.result }
        for _ in 0..<2 where written[piece] ?? 0 != edits.count(of: piece) { try? await save(piece, to: file) }
    }

    /// `settled`, for the piece to open again from its file: until `goOn` its screens take no more work, which the piece opened again
    /// would not have (#1496). What the musician's hand is at now is finished first.
    func rest(_ piece: Int32) async {
        while !Task.isCancelled, works(on: piece).contains(where: \.isAtWork) { try? await Task.sleep(for: .milliseconds(50)) }
        works(on: piece).forEach { $0.rests(true) }
        await settled(piece)
    }

    /// The piece stays on its screens after all, and they take the musician's work again.
    func goOn(_ piece: Int32) {
        works(on: piece).forEach { $0.rests(false) }
    }

    private func works(on piece: Int32) -> [any PieceWorkKeeping] { (keepers[piece] ?? []).compactMap(\.work) }

    /// The piece written to the file, whole, as it is when the write begins, after the write of that file there is;
    /// ends when it is on the disk, or throws why it is not.
    func save(_ piece: Int32, to url: URL, now: Date = Date()) async throws {
        let file = url.standardizedFileURL
        if let next = waiting[file], next.piece == piece { return try await next.task.value }
        let before = last[file]?.task
        number += 1
        let mine = number
        let task: Task<Void, Error> = Task {
            _ = await before?.result
            if waiting[file]?.number == mine { waiting[file] = nil }
            let count = edits.count(of: piece)
            asked[piece] = count
            defer { if last[file]?.number == mine { last[file] = nil } }
            try await writing(piece, file, now)
            written[piece] = count
            if files[piece] == file { stamps[piece] = FileStamp(file) }
        }
        last[file] = Write(number: mine, piece: piece, task: task)
        waiting[file] = last[file]
        try await task.value
    }

    // MARK: - The writing itself

    /// Asks music-core for the piece's project file and writes it, whole, to the url. The answer is read and the file
    /// written off the main actor (a nonisolated async function runs on the generic executor in the app's Swift 5 mode),
    /// so neither the reading of a project file of several MB nor its writing holds the screen. Throws music-core's
    /// refusal. Nothing is written for a piece being deleted (`discard`).
    nonisolated private static func write(_ piece: Int32, to url: URL, now: Date) async throws {
        let request = "{\"now\": \"\(ISO8601DateFormatter().string(from: now))\"}"
        let text = await MusicCore.run { PieceCore(piece: piece).send(.projectSave, request) }
        if PieceEdits.refused(text) {
            throw ProjectError.core(facadeObject(text)?["message"] as? String, else: .notSaved)
        }
        try discarded.unlessHeld(piece) { try Data(text.utf8).write(to: url, options: .atomic) }
    }

    // MARK: - A piece deleted while it is open

    nonisolated private static let discarded = PieceNumbers()

    /// The open piece is being deleted (`PolkaLibraryRoot.deleteOpen`): from here on no file is written for it, whoever
    /// asks (its screen as it goes, an edit, the app leaving), so its file is not written back once it has gone. A file
    /// being written now is written first. The piece's number is never another piece's (music-core counts them up), so
    /// the piece stays discarded until `takeBack`.
    nonisolated static func discard(piece: Int32) {
        discarded.hold(piece, true)
    }

    /// The piece's file would not go: it is written again as before.
    nonisolated static func takeBack(piece: Int32) {
        discarded.hold(piece, false)
    }

    nonisolated static func isDiscarded(_ piece: Int32) -> Bool {
        discarded.holds(piece)
    }
}

/// The numbers of the open pieces held from a step, behind a lock: the step and the holding never overlap, on any thread.
private final class PieceNumbers: @unchecked Sendable {
    private let lock = NSLock()
    private var held: Set<Int32> = []

    func hold(_ piece: Int32, _ on: Bool) {
        lock.lock()
        defer { lock.unlock() }
        if on { held.insert(piece) } else { held.remove(piece) }
    }

    func holds(_ piece: Int32) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return held.contains(piece)
    }

    /// Runs `step` unless the piece is held; a holding asked meanwhile waits for it.
    func unlessHeld(_ piece: Int32, _ step: () throws -> Void) rethrows {
        lock.lock()
        defer { lock.unlock() }
        if !held.contains(piece) { try step() }
    }
}

/// The changes made to each open piece that its project file keeps, counted as music-core makes them, on its thread.
/// `MusicCore.call` tells every answer here, so a change is written whoever makes it: no screen has to ask for it.
final class PieceEdits: @unchecked Sendable {
    static let shared = PieceEdits()

    /// The calls that change what the piece's file keeps of the musician's work. Not here: a call that only reads or
    /// shows; `select`, whose place the resume point keeps; and the calls of a step made of several (the materials'
    /// `sources.*` and `performance.*`, `drafts.*`, a PDF's `document.*` but its ink, `pieces.save`), whose controller writes the
    /// file when the step is whole. tests/shared/facade-calls-contract.test.mjs has every call the app sends in one of
    /// the two.
    static let calls: Set<String> = [
        "phrases.edit", "labels.edit", "ownReading.edit", "resume.save", "path.step", "tempo.set", "lines.set", "lines.read", "settings.override",
        "fingering.set", "fingering.remove", "ink.add", "ink.remove", "document.ink.add", "document.ink.remove", "highlight.add", "highlight.remove",
        "note.add", "note.change", "note.remove", "bookmark.add", "bookmark.change", "bookmark.remove",
        "check.resolve", "check.mark", "check.unmark", "idea.keep", "project.metadata",
        "corrections.change", "corrections.remove", "corrections.revert", "corrections.undo", "corrections.acceptDraft",
        "corrections.undoDraft", "corrections.variant", "corrections.layer", "corrections.drop", "corrections.save",
        "recording.segment.add", "recording.segment.change", "recording.segment.remove", "recording.sound.set",
    ]

    /// A change tried on a piece opened only to read (`OpenPiece.readOnly`), by its number, on the main actor: one music-core
    /// refused, whoever asked it, or one whose first step was not opened (`OpenPiece.triesChange`). The piece's screen says
    /// why (PolkaReadOnlyHost), so no caller has words of its own for it.
    let readOnlyTried = PassthroughSubject<Int32, Never>()

    private let lock = NSLock()
    /// Guarded by `lock`.
    private var counts: [Int32: Int] = [:]
    /// The pieces changed by more than where the musician is in them (`resume.save`). Guarded by `lock`.
    private var worked: Set<Int32> = []

    /// How many changes were made to the piece since it opened.
    func count(of piece: Int32) -> Int {
        lock.lock()
        defer { lock.unlock() }
        return counts[piece] ?? 0
    }

    /// Whether the musician's work in the piece changed since it opened; where they are in it is not work.
    func isWorked(_ piece: Int32) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return worked.contains(piece)
    }

    /// Whether music-core's answer is a refusal: told by its beginning, so a project file of several MB is not parsed for it.
    static func refused(_ answer: String) -> Bool {
        answer.hasPrefix(#"{"error""#)
    }

    /// Whether music-core refused a change because a later build saved the piece (its `LaterBuildsPiece`).
    static func refusedReadOnly(_ answer: String) -> Bool {
        answer.hasPrefix(#"{"error":"readOnly""#)
    }

    /// music-core answered `call` on the piece: a change it made is counted and told to the keeper of the files, one it
    /// refused for the piece is only to be read to the piece's screen, on the main actor. The file's own saving is not the
    /// musician's change, and any other refusal changed nothing.
    func answered(_ call: String, on piece: Int32, _ answer: String) {
        guard piece != 0 else { return }
        if Self.refusedReadOnly(answer), call != PieceCore.Call.projectSave.rawValue {
            Task { @MainActor in readOnlyTried.send(piece) }
        }
        guard Self.calls.contains(call), !Self.refused(answer) else { return }
        lock.lock()
        counts[piece, default: 0] += 1
        if call != PieceCore.Call.resumeSave.rawValue { worked.insert(piece) }
        lock.unlock()
        Task { @MainActor in PieceFileKeeper.shared.edited(piece) }
    }
}

extension OpenPiece {
    /// Whether what a change begins with may open (a name's dialog, the pencil's lens); on a piece opened only to read it may
    /// not, and the piece's screen says why (`PieceEdits.readOnlyTried`) before anything is typed or written in vain.
    @MainActor
    func triesChange() -> Bool {
        if readOnly { PieceEdits.shared.readOnlyTried.send(id) }
        return !readOnly
    }
}
