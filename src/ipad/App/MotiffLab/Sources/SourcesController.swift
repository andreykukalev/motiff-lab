import PDFKit
import SwiftUI

/// The piece's sources on its screen (version 0.6; decision record 0030): music-core's
/// `sources.layers` for this iPad, with the recordings whose sound is kept here, and the Sources sheet's operations, each
/// saved to the project file at once. What changes the working notes («Сделать рабочими», an Undo) opens the piece
/// again in its screen's place (`reopen`). The player's own files are never changed: a recording is a copy kept in
/// Application Support (`OriginalSounds`), a linked original is only unlinked by music-core.
@MainActor
final class SourcesController: ObservableObject {
    @Published private(set) var layers = SourceLayers()
    @Published var toast: SourcesToast?
    /// Why the last operation was not done, in the player's words; nil when it was.
    @Published var status: String?
    /// The last change refused was "unavailable": `status` is music-core's words to the player, not developer text (v1.4).
    private(set) var refusedInWords = false
    /// The original whose pages or sound are with the scan server now.
    @Published private(set) var reading: String?
    /// How hearing a recording goes, in the player's words (`RecordingHearing`); nil while none is heard.
    @Published private(set) var progress: String?
    /// Notes just recognised, shown highlighted once.
    @Published var fresh: String?
    /// The recording heard over the view shown («Исполнение», `PerformanceCapsule`); nil while none is. Picking a view
    /// leaves it as it is (v0.10, finding 24).
    @Published var performance: String?
    /// The draft of another piece a fragment just went into (v1.2, collage), whose toast offers «Открыть»; nil while none
    /// is told (`DraftElsewhereToast`).
    @Published var addedElsewhere: DraftAddedElsewhere?
    /// A step of a draft is on its way, or the draft's view is opening again after one (v1.4): another is not sent until
    /// then, and the draft's cards that read it hold their steps; also a fragment going into one (v1.5). Written only in
    /// SourcesDrafts.swift (`draftStep`, `acceptProposal`, `reopening`, `addToDraft`, `createWithRecording`).
    @Published var stepping = false

    private(set) var piece: Int32 = 0
    private(set) var projectId: String?
    /// The project file the piece is saved to; nil for none.
    private(set) var file: URL?
    /// The screen of the piece's other view this one handed the recording to (`handOver`), until it goes.
    private var handedTo: URL?
    /// The sound of the recording heard (`PerformanceCapsule`): the app's one, so it goes on from screen to screen.
    var listening = RecordingListening.shared
    /// Keeps the screen's view and opens the piece's project file again in its place.
    var reopen: (() async -> Void)?
    let text = UIText.current

    /// `layers` are the ones the screen before handed over (SourcesHandover), shown until the piece's own are read.
    init(layers handed: SourceLayers? = nil) {
        if let handed { layers = handed }
    }

    /// The ids of the originals whose sound is kept on this iPad, for music-core to count them here.
    var here: [String] { projectId.map { OriginalSounds.ids(project: $0) } ?? [] }

    /// The piece's sources as it opens; the sounds of recordings deleted meanwhile leave this iPad. The recording the
    /// screen before handed over (`handOver`) goes on over this one when this piece shows it, and stops when it does not.
    func load(piece: Int32, file: URL?) async {
        self.piece = piece
        self.file = file
        if projectId == nil {
            let answer = await MusicCore.run { PieceCore(piece: piece).send(.sources) }
            projectId = facadeObject(answer)?["projectId"] as? String
        }
        // Only from an answer read: a piece whose sources could not be read keeps every sound.
        let read = await refresh()
        if read, let projectId {
            OriginalSounds.forget(project: projectId, keeping: Set(layers.originals.filter { !$0.isRemoved && $0.isRecording }.map(\.id)))
        }
        takeHanded(by: file, read: read, gone: Task.isCancelled)
    }

    /// The recording the screen before handed to the screen of `file` (`handOver`): heard on here when the sources were
    /// read and this switch shows it; its sound stops when they were not, when it does not, or when the screen has gone
    /// while they were read (its task cancelled: no capsule would ever show it).
    func takeHanded(by file: URL?, read: Bool, gone: Bool) {
        guard let handed = SourcesHandover.performance(for: file) else { return }
        if read, !gone, layers.shownViews.contains(where: { $0.id == handed && $0.kind == "performance" }) {
            performance = handed
        } else {
            listening.cancelHandOver()
        }
    }

    /// The screen of `file` shows no switch, so not the recording the screen before handed over (`handOver`): its sound
    /// stops.
    func stopHandedRecording(for file: URL?) {
        if SourcesHandover.performance(for: file) != nil { listening.cancelHandOver() }
    }

    /// The screen of `file` goes without handing the piece over (Back, ✕, or a switch to its other view that never ran):
    /// the recording handed to it or by it is heard no more once no capsule shows it (v0.10 s-2 review).
    func leave(_ file: URL?) {
        _ = SourcesHandover.performance(for: file)
        withdrawHandOver()
        listening.cancelHandOver()
    }

    /// The switch to the piece's other view came back (`handOver` before it). When it never ran, the piece is still open
    /// here: the hand-over is withdrawn, so this screen's capsule going (focus, ✕, Back) stops the sound as before, and a
    /// later switch finds no recording left waiting for it (v0.10 s-2 review, round 2).
    func switchReturned() {
        guard handedTo != nil, !ClosedPieces.isClosed(piece) else { return }
        withdrawHandOver()
        listening.cancelHandOver()
    }

    /// The screen went, the piece handed over (its piece closed): the hand-over went through, nothing is withdrawn.
    func handedAway() {
        handedTo = nil
    }

    /// ✕ on the capsule: the recording is put away, and no screen it was handed to hears it later.
    func putAway() {
        performance = nil
        withdrawHandOver()
    }

    private func withdrawHandOver() {
        guard let handedTo else { return }
        _ = SourcesHandover.performance(for: handedTo)
        self.handedTo = nil
    }

    /// The screen hands the piece over to its other view, the screen of `file` (the PDF or the notes of the same project
    /// file): that screen draws this switch from its first frame, and the recording heard goes on over it (v0.10,
    /// finding 24).
    func handOver(to file: URL?) {
        SourcesHandover.give(layers, to: file)
        guard let performance, let file else { return }
        SourcesHandover.give(performance: performance, to: file)
        handedTo = file
        listening.handOver()
    }

    /// Reads the sources again; false when music-core did not answer them.
    @discardableResult
    func refresh() async -> Bool {
        guard let read = await PieceCore(piece: piece).sourceLayers(request()).value.map(SourceLayers.init) else { return false }
        layers = read
        if let performance, !layers.views.contains(where: { $0.id == performance && $0.kind == "performance" && !$0.hidden }) {
            self.performance = nil
        }
        return true
    }

    // MARK: - The sheet's operations

    /// «Показывать в переключателе»: hides the view from the switch or shows it again; the view hidden while shown gives
    /// way to the working notes.
    func setHidden(_ id: String, _ hidden: Bool) async {
        await change(.sourcesViewHide, ["id": id, "hidden": hidden])
        if hidden, performance == id { performance = nil }
    }

    /// A PDF or photos added as an original without recognising it (photos of pages as one PDF of images, `kind`
    /// "images", made by the sheet from the document camera): kept in the project file on this iPad, never online.
    /// The first added to a piece that is only its recording opens the piece again in its place (`reopen`, v1.1).
    func addPages(_ data: Data, fileName: String, kind: String) async {
        var fields: [String: Any] = ["kind": kind, "fileName": fileName, "kept": "file", "data": data.base64EncodedString(), "now": Self.now()]
        if let pages = PDFDocument(data: data)?.pageCount, pages > 0 { fields["pages"] = pages }
        // A piece that was only its recording opens again as music-core now holds it: a PDF piece with its first PDF.
        let onlyRecording = layers.working == nil && !layers.originals.contains { $0.isPages && !$0.isRemoved }
        if await change(.sourcesOriginalAdd, fields) != nil {
            await tell(SourcesToast(text: text.format("sources.sheet.toastAdded", fileName)), reopening: onlyRecording)
        }
    }

    /// A file picked in Files (a PDF, the same file as a deleted original, a score's file as a version), read once and
    /// never changed, as «Привязать оригинал» reads one (`LinkedFile.read`: coordinated, off the main thread, so a file
    /// only in iCloud is downloaded first); nil, with why in `status`, when it cannot be read. E-sources-2: before, it was
    /// read on the main thread without coordination, and a file that could not be read was dropped with nothing said.
    func read(picked url: URL) async -> Data? {
        switch await LinkedFile.read(url) {
        case .failure(let problem):
            status = problem.text(text)
            return nil
        case .success(let data):
            return data
        }
    }

    /// A recording added as an original without hearing it: its sound copied here (kept "device"), its description in the
    /// project file. The same recording as a deleted one comes back with its id, as music-core knows it by its bytes.
    func addRecording(_ picked: URL) async {
        guard let projectId else { return }
        let sound = OriginalSounds.picked(picked)
        var fields: [String: Any] = ["kind": "audio", "fileName": sound.fileName, "kept": "device", "now": Self.now()]
        if let milliseconds = sound.milliseconds { fields["durationMs"] = milliseconds }
        if let data = sound.data { fields["data"] = data.base64EncodedString() }
        guard let object = await change(.sourcesOriginalAdd, fields), let id = object["id"] as? String else { return }
        guard OriginalSounds.keep(picked, project: projectId, original: id) else {
            status = text["sources.sheet.soundNotKept"]
            return
        }
        await refresh()
        toast = SourcesToast(text: text.format("sources.sheet.toastAdded", picked.lastPathComponent))
    }

    /// «Удалить только оригинал» or «Удалить вместе с нотами» (0030, section 4): the toast undoes it by writing the file
    /// back as it was.
    func remove(_ original: SourceLayers.Original, withNotes: Bool) async {
        guard let before = await snapshot() else { return }
        let versions = versionIds
        guard await change(.sourcesOriginalRemove, ["id": original.id, "withNotes": withNotes, "now": Self.now()]) != nil else { return }
        if performance == original.id { performance = nil }
        await removed(SourcesToast(text: text[withNotes ? "sources.sheet.toastGoneWith" : "sources.sheet.toastGone"], undo: .restore(before)), versions: versions)
    }

    /// «Удалить ноты…»: the Notes and their corrections; the original stays.
    func remove(_ notes: SourceLayers.Notes) async {
        guard let before = await snapshot() else { return }
        let versions = versionIds
        guard await change(.sourcesNotesRemove, ["id": notes.id]) != nil else { return }
        await removed(SourcesToast(text: text["sources.sheet.toastNotesGone"], undo: .restore(before)), versions: versions)
    }

    /// The versions among the Notes, by id.
    private var versionIds: Set<String> { Set(layers.notes.filter { $0.role == "version" }.map(\.id)) }

    /// A removal done, its toast shown. When a version went with it (one of `versions`, the ones there were), its markers
    /// and the bars taken from it leave the score, which music-core's open notes still hold: the piece opens again in its
    /// place from the file just saved (`reopen`, as «Сделать рабочими»), the toast with its Undo on the next screen.
    private func removed(_ done: SourcesToast, versions: Set<String>) async {
        await tell(done, reopening: !versions.isSubset(of: versionIds))
    }

    /// The toast of what was just done: shown here, or, when the piece opens again in this screen's place (`reopening`,
    /// `reopen`), handed to the next screen (SourcesHandover), which shows it.
    func tell(_ done: SourcesToast, reopening: Bool) async {
        guard reopening, let file, let reopen else {
            toast = done
            return
        }
        SourcesHandover.give(done, to: file)
        await reopen()
    }

    /// Whether the original can be recognised here: on a piece with working notes, a PDF or photos whose bytes are kept in
    /// the piece here (v0.10, findings 26 and 28); a recording whose sound is on this iPad, also on a piece with no notes
    /// yet, whose working notes it then gives (v1.1, finding 29).
    func canRecognise(_ original: SourceLayers.Original) -> Bool {
        original.isHere && (original.isRecording || (original.isPages && original.kept == "file" && layers.working != nil))
    }

    /// «Распознать», the first time or again, the one path of recognising an original: what it is read from goes to the
    /// scan server (the player's yes is the panel's Send): the pages to the one chosen (`address`), a recording's sound to
    /// Motiff Lab's. The notes it reads become new Notes of that original beside the ones there are, which keep their
    /// corrections, and the working notes stay as they are (`keepRecognised`); a piece with no notes yet takes them as its
    /// working notes and opens again on them (v1.1, finding 29). Answers why not, or nil once done; while another original
    /// is being recognised, which one (`readingOther`), and nothing is sent.
    /// A recording is heard with `frame`, what the player chose in the sheet (v1.8 з-6, 0037).
    func recognise(_ original: SourceLayers.Original, address: URL?, account: Account, frame: FrameChoice = FrameChoice()) async -> String? {
        await setReading(original) {
            if original.isRecording {
                switch await hearRecording(original, account: account, frame: frame, progress: { self.progress = $0 }) {
                case .failure(let refusal): return refusal.words
                case .success(let heard): return await keepRecognised(.sourcesNotesHear, heard)
                }
            }
            guard let address else { return Self.noScanServer(text) }
            switch await readPages(original, address: address, account: account) {
            case .failure(let refusal): return refusal.words
            case .success(let read): return await keepRecognised(.sourcesNotesRecognise, read)
            }
        }
    }

    /// Sets `reading`, the one owner of which original is with the scan server now, to `original` while `run` goes, and
    /// clears it and `progress` after; Sources' «Распознать» and Check's «Распознать заново с отметками»
    /// (`Workspace/ScoreMarkedReading`) both go through it. E-sources-1: one recognition at a time; while one goes on, the
    /// words of which (`readingOther`), and `run` is not run.
    func setReading(_ original: SourceLayers.Original, during run: () async -> String?) async -> String? {
        if reading != nil { return Self.readingOther(reading, than: nil, in: layers, text: text) }
        reading = original.id
        defer {
            reading = nil
            progress = nil
        }
        return await run()
    }

    /// The original's pages as kept in the piece, and its file's name; music-core's words when it has none. Read to be
    /// recognised (`SourcesRecognising.swift`) or opened (`openOriginal`).
    func keptPdf(_ original: SourceLayers.Original) async -> Result<(data: Data, fileName: String), Refusal> {
        let kept = await call(.sourcesPdf, ["id": original.id])
        guard let object = facadeObject(kept), let base64 = object["pdf"] as? String, let data = Data(base64Encoded: base64) else {
            return .failure(Refusal(words: facadeObject(kept)?["message"] as? String ?? text["pdf.readNone"]))
        }
        return .success((data, object["fileName"] as? String ?? original.fileName))
    }

    /// The notes recognised kept by music-core (`name`, the call of the kind of original read) as new Notes of their
    /// original, shown fresh once, saved, and told in the toast. On a piece with no notes until now they are its working
    /// notes: the piece opens again on them in this screen's place (`reopen`), the toast on the next screen (v1.1,
    /// finding 29). Answers why not, or nil once kept. Also how the marked pages read again are kept
    /// (`Workspace/ScoreMarkedReading`).
    func keepRecognised(_ name: PieceCore.Call, _ read: Recognised) async -> String? {
        let first = layers.working == nil
        var fields = read.fields
        var answer = await call(name, fields)
        if let dropped = read.dropped, facadeObject(answer)?["error"] as? String == "badRequest" {
            fields[dropped] = nil
            answer = await call(name, fields)
        }
        guard let kept = SourceLayers(answer: answer), let id = facadeObject(answer)?["id"] as? String else {
            return facadeObject(answer)?["message"] as? String ?? text["pdf.readNone"]
        }
        layers = kept
        fresh = id
        status = nil
        await save()
        // A recording heard with the piece's Notes that did not match them says why its bars are its own (0037 section 3).
        let refused = ((facadeObject(answer)?["frame"] as? [String: Any])?["refused"] as? String).map { ["text": $0] as [String: Any] }
        await tell(SourcesToast(text: Self.toastText(read.toast, adding: facadeObject(answer)?["carried"], facadeObject(answer)?["marked"], refused)), reopening: first)
        return nil
    }

    /// «Сделать рабочими» (0030, section 4 as amended): the badge moves to these notes, the working notes until now stay
    /// as other Notes, and the piece opens again on them; the toast on the next screen undoes it.
    func makeWorking(_ notes: SourceLayers.Notes) async {
        guard let file, layers.working != nil, let before = await snapshot() else { return }
        let title = layers.title(of: notes, text)
        guard let answer = await swapWorking(to: notes.id) else { return }
        // E-sheet-1: Undo writes the file back; the work followed by bars may not map back exactly (v1.5 c-11b).
        let done = Self.toastText(text.format("sources.sheet.toastWorking", title), adding: answer["followed"])
        SourcesHandover.give(SourcesToast(text: done, undo: .restore(before)), to: file)
        await reopen?()
    }

    /// The toast's Undo.
    func undo() async {
        guard let undo = toast?.undo else { return }
        toast = nil
        switch undo {
        case .restore(let before):
            guard let file else { return }
            do {
                try Data(before.utf8).write(to: file, options: .atomic)
            } catch {
                status = error.localizedDescription
                return
            }
            await reopen?()
        case .draftStep(let draft):
            // Only the draft changes: its view, when shown, opens again itself (`SourcesToastView`'s `then`).
            await change(.draftsUndo, ["draft": draft])
        case .draftMade(let draft):
            // The draft goes; its view, when shown, closes itself (`DraftStepToast`).
            await change(.draftsRemove, ["draft": draft])
        }
    }

    /// The bytes of another PDF or photos kept in the piece, opened in music-core as a PDF of its own for its view,
    /// shown as it is (nothing drawn on it is kept: music-core keeps page marks for the first PDF only).
    func openOriginal(_ original: SourceLayers.Original, title: String) async -> OpenPiece? {
        let data: Data
        switch await keptPdf(original) {
        case .failure(let refusal):
            status = refusal.words
            return nil
        case .success(let kept): data = kept.data
        }
        let name = original.fileName.lowercased().hasSuffix(".pdf") ? original.fileName : original.fileName + ".pdf"
        let request = facadeRequest(["language": text.language])
        let answer = await MusicCore.run { MusicCore.open(fileName: name, data: data, request: request) }
        guard let opened = facadeObject(answer), let number = (opened["piece"] as? NSNumber)?.int32Value, number > 0, opened["document"] is [String: Any] else {
            status = facadeObject(answer)?["message"] as? String ?? text["originals.unreadable"]
            return nil
        }
        return OpenPiece(id: number, title: title, pages: [], timemap: "", isDocument: true)
    }

    /// Other Notes to look at: opened by music-core under a number of their own only to be shown (`sources.notes.open`,
    /// "readOnly"), so the piece itself stays as it is; the screen closes the number when it goes. Nil when they cannot
    /// be shown, with why in `status`.
    func openNotes(_ notes: SourceLayers.Notes, title: String, at tick: Double?) async -> OpenPiece? {
        await openShown(.sourcesNotesOpen, ["id": notes.id], title: title, at: tick)
    }

    /// What `name` opens under a number of its own only to be shown ("readOnly", other Notes), engraved; nil, with why in
    /// `status`, when it cannot be shown.
    func openShown(_ name: PieceCore.Call, _ fields: [String: Any], title: String, at tick: Double?) async -> OpenPiece? {
        let piece = self.piece
        let request = facadeRequest(fields)
        let answer = await MusicCore.run { PieceCore(piece: piece).send(name, request) }
        return await engraveShown(answer, title: title, at: tick, draft: nil)
    }

    /// A view music-core opened under a number of its own only to be shown (its answer, `opening`), engraved, with a
    /// draft's places when it is one (`draft`); nil, with why in `status`, when it cannot be shown, its number closed.
    func engraveShown(_ opening: String, title: String, at tick: Double?, draft: DraftViewAnswer.Draft?) async -> OpenPiece? {
        let evenBars = DeviceSettings.shared.isOn("score.evenBars")
        let opened: Result<OpenPiece, EngraveError> = await MusicCore.run {
            let answer = facadeObject(opening)
            guard let number = (answer?["piece"] as? NSNumber)?.int32Value, number > 0 else {
                return .failure(EngraveError(message: answer?["message"] as? String ?? ""))
            }
            switch Engraver.engrave(piece: number, title: title, evenBars: evenBars) {
            case .success(let engraving):
                var shown = OpenPiece(id: number, title: title, pages: engraving.pages, timemap: engraving.timemap, appWrittenBars: engraving.appWrittenBars, greyNotes: engraving.greyNotes)
                shown.draft = draft
                shown.shownOnly = true
                return .success(shown)
            case .failure(let error):
                _ = MusicCore.close(piece: number)
                return .failure(error)
            }
        }
        switch opened {
        case .success(var piece):
            piece.landing = tick.map { .tick($0) }
            return piece
        case .failure(let error):
            status = error.message.isEmpty ? text["pdf.readNone"] : error.message
            return nil
        }
    }

    // MARK: - Calls

    /// «Сделать рабочими» in music-core, saved: its answer, or nil, with why in `status`, when it was refused.
    private func swapWorking(to id: String) async -> [String: Any]? {
        let piece = self.piece
        let request = facadeRequest(["id": id])
        let answer = await MusicCore.run { PieceCore(piece: piece).send(.sourcesMakeWorking, request) }
        guard let object = facadeObject(answer), object["error"] == nil else {
            status = facadeObject(answer)?["message"] as? String ?? text["sources.sheet.failed"]
            return nil
        }
        await save()
        return object
    }

    /// One of the sheet's operations, answered as the sources; saved to the project file at once. Nil, with why in
    /// `status`, when music-core refused it. `on`: the piece the call goes to, this one's unless notes opened only to be
    /// shown over it are (a fragment for a draft taken there, `SourcesDrafts.swift`).
    @discardableResult
    func change(_ name: PieceCore.Call, _ fields: [String: Any], on shown: Int32? = nil) async -> [String: Any]? {
        let answer = await call(name, fields, on: shown)
        guard let object = facadeObject(answer), object["error"] == nil, let read = SourceLayers(answer: answer) else {
            status = facadeObject(answer)?["message"] as? String ?? text["sources.sheet.failed"]
            refusedInWords = facadeObject(answer)?["error"] as? String == "unavailable"
            return nil
        }
        status = nil
        layers = read
        await save()
        return object
    }

    private func call(_ name: PieceCore.Call, _ fields: [String: Any] = [:], on shown: Int32? = nil) async -> String {
        let body = request(fields)
        let piece = shown ?? self.piece
        return await MusicCore.run { PieceCore(piece: piece).send(name, body) }
    }

    /// A request of the sheet's calls: its fields, with this iPad and the originals whose sound it keeps.
    private func request(_ fields: [String: Any] = [:]) -> String {
        var request = fields
        request["device"] = "ipad"
        request["here"] = here
        return facadeRequest(request)
    }

    func save() async {
        if let file { try? await ProjectFiles.save(piece: piece, to: file) }
    }

    /// The project file as it is now, for an Undo or a copy to look at.
    func snapshot() async -> String? {
        let piece = self.piece
        let request = facadeRequest(["now": Self.now()])
        let saved = await MusicCore.run { PieceCore(piece: piece).send(.projectSave, request) }
        guard let object = facadeObject(saved), object["error"] == nil else {
            status = facadeObject(saved)?["message"] as? String ?? text["sources.sheet.failed"]
            return nil
        }
        return saved
    }

    static func now() -> String {
        ISO8601DateFormatter().string(from: Date())
    }
}
