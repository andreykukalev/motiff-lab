import Foundation

/// The pieces of the stack made ready before they are asked for (instruction of 30 December, part 11): the PDFs that lie elsewhere come to
/// this iPad as their piece is put on the stack, and once nothing else goes on, the pieces not open yet are opened one at a time, in the
/// stack's order from the one on the screen, and their first sheets drawn (FirstSheets). A piece asked for then only takes the screen. One
/// whose file somebody wrote meanwhile is opened anew. The library's opening asks here (`HeldPieces.ahead`).
@MainActor
final class PiecesAhead: ObservableObject {
    /// The pieces whose PDF is on its way to this iPad.
    @Published private(set) var loading: Set<URL> = []

    /// How many pieces wait open, and how large their files and PDFs may be together.
    private static let most = 8
    private static let bytes: Int64 = 64 << 20
    /// How long nothing was opened or put on the stack before the next are opened.
    private static let settles = Duration.seconds(3)

    private struct Ready {
        let piece: OpenPiece
        let stamp: FileStamp
    }

    /// The stack's files, in order.
    private let stack: () -> [URL]
    private let library: LibraryModel
    /// Whether the iPad has the time: nothing opens and nothing sounds.
    private let mayWork: () -> Bool
    private var ready: [URL: Ready] = [:]
    private var opening: (file: URL, task: Task<Void, Never>)?
    private var going: Task<Void, Never>?
    /// The PDFs that lie elsewhere and are here by now.
    private var loaded: Set<URL> = []

    init(library: LibraryModel, stack: @escaping () -> [URL], mayWork: @escaping () -> Bool) {
        (self.library, self.stack, self.mayWork) = (library, stack, mayWork)
    }

    /// The stack, the piece on the screen or the notes' room is another: what is of no use goes, and the rest is made ready in its time.
    func changed() {
        let files = Set(stack())
        let old = ready.filter { !files.contains($0.key) || FileStamp($0.key) != $0.value.stamp }
        close(old.map(\.value.piece))
        old.keys.forEach { ready[$0] = nil }
        FirstSheets.shared.keep(Set(ready.values.map(\.piece.id)))
        load(files)
        going?.cancel()
        going = Task { [weak self] in
            guard (try? await Task.sleep(for: Self.settles)) != nil else { return }
            await self?.makeReady()
        }
    }

    /// The piece of `file` opened ahead, for the screen to have from here on; nil where there is none, or its file is another by now.
    func take(_ file: URL) async -> OpenPiece? {
        if let opening, opening.file == file { await opening.task.value }
        guard let made = ready.removeValue(forKey: file) else { return nil }
        guard FileStamp(file) == made.stamp else {
            close([made.piece])
            return nil
        }
        return made.piece
    }

    /// iPadOS wants its memory back: nothing waits open until the stack or the piece on the screen changes.
    func letGo() {
        going?.cancel()
        close(ready.values.map(\.piece))
        ready = [:]
        FirstSheets.shared.keep([])
        FirstSheets.shared.end()
    }

    /// The files to be ready, in the order they are likely to be asked for, as many as fit.
    static func wanted(_ files: [URL], after current: URL?, isOpen: (URL) -> Bool, bytes: (URL) -> Int64) -> [URL] {
        let next = files.firstIndex { $0 == current }.map { files[($0 + 1)...] + files[..<$0] } ?? files[...]
        var room = Self.bytes
        return next.filter { !isOpen($0) }.prefix(most).filter { file in
            let taken = bytes(file)
            guard taken <= room else { return false }
            room -= taken
            return true
        }
    }

    /// Opens and draws what is wanted, one after another.
    func makeReady() async {
        defer { if !Task.isCancelled { FirstSheets.shared.end() } }
        let files = Self.wanted(stack(), after: library.piece?.file, isOpen: { library.held.piece(of: $0, shown: library.piece) != nil }, bytes: bytes)
        for file in files where !loading.contains(file) {
            while !mayWork() {
                guard (try? await Task.sleep(for: .seconds(1))) != nil else { return }
            }
            await open(file)
            guard !Task.isCancelled, let made = ready[file] else { continue }
            await FirstSheets.shared.draw(made.piece)
            if Task.isCancelled { return }
        }
    }

    private func open(_ file: URL) async {
        guard ready[file] == nil, !Task.isCancelled, let stamp = FileStamp(file) else { return }
        let summary = library.summaries[file], language = library.language
        let task = Task {
            if case .success(let piece) = await PieceFileOpening.open(file, summary, language: language) { ready[file] = Ready(piece: piece, stamp: stamp) }
        }
        opening = (file, task)
        await task.value
        opening = nil
    }

    private func bytes(_ file: URL) -> Int64 {
        let own = (try? file.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
        guard let summary = library.summaries[file], AwayPdf.isAway(summary) else { return Int64(own) }
        return Int64(own) + (summary.originals.first(where: \.isDocument)?.bytes ?? 0)
    }

    private func close(_ pieces: [OpenPiece]) {
        guard !pieces.isEmpty else { return }
        Task { for piece in pieces { _ = await MusicCore.run { MusicCore.close(piece: piece.id) } } }
    }

    /// The PDFs of `files` that lie in a folder elsewhere and are not downloaded come here; one that did not is asked for with the next change.
    private func load(_ files: Set<URL>) {
        loaded.formIntersection(files)
        for file in files where !loaded.contains(file) && !loading.contains(file) {
            guard let summary = library.summaries[file], AwayPdf.isAway(summary) else { continue }
            Task {
                guard case .failure(.offline) = await AwayPdf.read(file, summary, reading: { await LinkedFile.readHere($0) }) else { return loaded.formUnion([file]) }
                guard !loading.contains(file) else { return }
                loading.insert(file)
                let came = await AwayPdf.read(file, summary)
                loading.remove(file)
                guard case .success = came else { return }
                loaded.insert(file)
                changed()
            }
        }
    }
}
