import PDFKit
import SwiftUI

/// What changes the materials of the open piece (PolkaMaterialsKeeping; canvas B-76, B-124; brief 4.13.7): a name, a place in the list of
/// sources, a recording or notes removed and brought back, other notes the main ones, a material added. Each change is music-core's, saved in the
/// piece's file at once; what cannot be done is told on the piece's line (`told`), and what was removed, with the way back. The library's
/// root owns it: its questions stand over whichever screen of the piece is on (PolkaMaterialsHost), and adding may open the piece again.
@MainActor
final class PolkaMaterialsKeeper: ObservableObject, PolkaMaterialsKeeping {
    struct Asking {
        let what: PolkaMaterialsAsked
        let materials: PolkaPieceMaterials
        /// What removing the notes asked about would do.
        var removing: NotesRemovingAnswer?
    }

    /// What is asked of the musician now.
    @Published private(set) var asking: Asking?
    /// The file of a material is being picked.
    @Published private(set) var picking: PolkaMaterialWay?
    /// What the piece's screen tells of the last change.
    @Published private(set) var told: PolkaSessionNotice?
    private let library: LibraryModel
    private let mainNotes: PolkaMainNotes
    private let intake: PolkaIntake
    /// What was removed last, a recording or notes, and the materials it was among, for «Вернуть».
    private var removed: (id: String, notes: Bool, materials: PolkaPieceMaterials)?
    /// The main notes removed last: the pen's steps kept are of them (`PolkaPieceReopening.reopen`).
    private var mainRemoved: String?
    private let heard: PolkaHeardNotes
    private var text: UIText { UIText.of(library.language) }

    init(library: LibraryModel, mainNotes: PolkaMainNotes, intake: PolkaIntake = .shared) {
        (self.library, self.mainNotes, self.intake) = (library, mainNotes, intake)
        heard = PolkaHeardNotes(reopening: mainNotes.reopening)
        heard.tell = { [weak self] in self?.told = $0 }
        PolkaStretchReadings.shared.tell = { [weak self] in self?.told = $0 }
    }

    // MARK: - What the panel asks for

    func ask(_ asked: PolkaMaterialsAsked, of materials: PolkaPieceMaterials) {
        guard materials.piece.triesChange() else { return }
        guard case .removeNotes(let notes) = asked else { return asking = Asking(what: asked, materials: materials) }
        Task {
            let removing = await PieceCore(piece: materials.piece.id).notesRemoving(notes.id).value
            guard library.piece?.id == materials.piece.id, asking == nil else { return }
            guard let removing else { return told = PolkaSessionNotice(text: text["polkaMaterials.notes.refused"]) }
            asking = Asking(what: asked, materials: materials, removing: removing)
        }
    }

    func list(_ id: String, _ listed: Bool, in materials: PolkaPieceMaterials) {
        guard materials.piece.triesChange() else { return }
        Task { await change(.sourcesViewHide, ["id": id, "hidden": !listed], in: materials) }
    }

    func makeMain(_ notes: SourceLayers.Notes, in materials: PolkaPieceMaterials) {
        guard materials.piece.triesChange() else { return }
        guard !materials.piece.isDocument else {
            let made = PolkaSessionNotice(text: text.format("sources.sheet.toastWorking", materials.name(of: notes)))
            Task { await changeNotes(.sourcesMakeWorking, notes.id, in: materials, told: made) }
            return
        }
        guard let main = mainNotes.reopening.notes else { return }
        Task {
            // Others on the screen may stand at another bar than the main ones under them.
            await materials.otherNotes?.leave()
            if await !mainNotes.make(notes, of: main) { told = PolkaSessionNotice(text: text["polkaPiece.others.notMade"]) }
        }
    }

    func add(_ way: PolkaMaterialWay, to materials: PolkaPieceMaterials) {
        guard materials.piece.triesChange() else { return }
        if way == .video { intake.pickVideo() } else { picking = way }
    }

    func bringBack() {
        guard let removed else { return }
        self.removed = nil
        guard !removed.notes else { return bringNotesBack(removed.id, in: removed.materials) }
        Task {
            guard await change(.sourcesOriginalRestore, ["id": removed.id, "now": SourcesController.now()], in: removed.materials) else { return }
            told = PolkaSessionNotice(text: text["polkaMaterials.recording.back"])
        }
    }

    func bringBack(_ notes: SourceLayers.RemovedNotes, in materials: PolkaPieceMaterials) {
        guard materials.piece.triesChange() else { return }
        bringNotesBack(notes.id, in: materials)
    }

    private func bringNotesBack(_ id: String, in materials: PolkaPieceMaterials) {
        Task { await changeNotes(.sourcesNotesRestore, id, in: materials, told: PolkaSessionNotice(text: text["polkaMaterials.notes.back"])) }
    }

    func recognise(_ recording: String, _ choice: FrameChoice, _ account: Account, in materials: PolkaPieceMaterials) {
        guard materials.piece.triesChange() else { return }
        Task { await heard.read(recording, choice, account, of: materials.piece, text) { materials.shown == recording } }
    }

    func keep(heard fields: [String: Any], of recording: String, in materials: PolkaPieceMaterials) async -> String? {
        guard materials.piece.triesChange() else { return nil }
        let kept = await heard.keep(fields, of: recording, in: materials.piece, text)
        await materials.read()
        return kept
    }

    // MARK: - What the musician answers

    func close() {
        asking = nil
    }

    func closePicking() {
        picking = nil
    }

    /// Another piece, or none, is on the screen: nothing of the one before is asked, brought back or read.
    func forget() {
        (asking, picking, removed) = (nil, nil, nil)
        heard.leave(text)
    }

    /// `name` for the original or the notes `id`; blank, the name of its file is shown again.
    func rename(_ id: String, _ name: String, in materials: PolkaPieceMaterials) async {
        await change(.sourcesRename, ["id": id, "name": name], in: materials)
    }

    /// The recording taken out of the piece; the notes made from it stay.
    func remove(_ recording: SourceLayers.Original, from materials: PolkaPieceMaterials) async {
        guard await change(.sourcesOriginalRemove, ["id": recording.id, "withNotes": false, "now": SourcesController.now()], in: materials) else { return }
        removed = (recording.id, false, materials)
        told = PolkaSessionNotice(text: text.format("polkaMaterials.recording.removed", recording.shown), offer: .bringMaterialBack)
    }

    /// The notes taken out of the piece, kept in its file for their return; without its main ones the piece is its PDF, at the page the
    /// notes show.
    func remove(_ notes: SourceLayers.Notes, from materials: PolkaPieceMaterials) async {
        let words = notes.isWorking ? text["polkaMaterials.notes.removed" + (materials.onPhotos ? ".photos" : "")] : text.format("polkaMaterials.notes.removedThese", materials.name(of: notes))
        if notes.isWorking { keepPage(of: materials) }
        guard await changeNotes(.sourcesNotesRemove, notes.id, in: materials, told: PolkaSessionNotice(text: words, offer: .bringMaterialBack)) else { return }
        removed = (notes.id, true, materials)
    }

    /// The PDF opens where it was left over the notes, else at the page of what they show.
    private func keepPage(of materials: PolkaPieceMaterials) {
        guard materials.on != .pdf, let pages = materials.pages, pages.starts.count > 1, let project = materials.piece.own?.id,
              let session = mainNotes.reopening.notes, session.piece.id == materials.piece.id else { return }
        PdfController.keep(page: pages.page(of: PolkaOtherNotes.seen(in: session)), of: project)
    }

    /// The file picked for a way to add, taken into the piece on the screen.
    func picked(_ url: URL, as way: PolkaMaterialWay) async {
        guard let piece = library.piece, let file = piece.file else { return }
        if way == .pdf { await addPdf(url, to: piece, file) } else { await intake.take(url, to: file, in: library) }
    }

    /// The piece's PDF, where it had none: the piece opens again with it beside its notes, or as a PDF with its recording.
    private func addPdf(_ url: URL, to piece: OpenPiece, _ file: URL) async {
        guard let data = await SourcesController(piece: piece.id, file: file).read(picked: url) else {
            return told = PolkaSessionNotice(text: text["polkaPdf.away.unread"], detail: text["polkaLibrary.told.again"])
        }
        guard OpenPiece.readablePdf(data) != nil else {
            let key = "polkaLibrary.pdfNotAdded." + (PDFDocument(data: data)?.isLocked == true ? "locked" : "damaged")
            return told = PolkaSessionNotice(text: text[key], detail: text[key + ".todo"])
        }
        // Meanwhile another piece may have come on the screen.
        _ = await mainNotes.reopening.inTurn(piece) { [self] open in await addInTurn(data, named: url.lastPathComponent, to: open) }
    }

    private func addInTurn(_ pdf: Data, named name: String, to piece: OpenPiece) async -> Bool {
        let sources = SourcesController(piece: piece.id, file: piece.file), reopening = mainNotes.reopening
        guard await sources.refresh() else { return false }
        await reopening.rest(piece)
        guard await reopening.isKept(piece) else { return notKept(piece) }
        await sources.addPages(pdf, fileName: name, kind: "pdf")
        guard sources.status == nil, await reopening.isKept(piece) else { return notKept(piece) }
        return await reopening.reopen(piece, on: .again(at: nil, told: PolkaSessionNotice(text: text.format("polkaMaterials.pdf.added", name))), sameNotes: true)
    }

    /// `piece` goes on as it was, which is told; always false.
    private func notKept(_ piece: OpenPiece) -> Bool {
        mainNotes.reopening.goOn(piece)
        told = unwritten
        return false
    }

    private var unwritten: PolkaSessionNotice { .unwritten(text) }

    /// One change of the piece's notes by music-core, `told` with what followed into them; false, told why, where it was refused or could
    /// not be written. Where the piece has main notes from then on, or none any more, it opens again from its file. The piece may have opened
    /// again since the materials were read, or be opening now, which ends first.
    @discardableResult
    private func changeNotes(_ call: PieceCore.Call, _ id: String, in materials: PolkaPieceMaterials, told notice: PolkaSessionNotice) async -> Bool {
        await mainNotes.reopening.inTurn(materials.piece) { [self] piece in
            await changeInTurn(call, id, in: piece.id == materials.piece.id ? materials : PolkaPieceMaterials(piece: piece), told: notice)
        }
    }

    private func changeInTurn(_ call: PieceCore.Call, _ id: String, in materials: PolkaPieceMaterials, told notice: PolkaSessionNotice) async -> Bool {
        let piece = materials.piece, reopening = mainNotes.reopening
        let sources = SourcesController(piece: piece.id, file: piece.file)
        await reopening.rest(piece)
        guard await reopening.isKept(piece) else {
            return notKept(piece)
        }
        guard let answer = await sources.change(call, ["id": id, "now": SourcesController.now(), "language": text.language]) else {
            reopening.goOn(piece)
            told = PolkaSessionNotice(text: text["polkaMaterials.failed"])
            return false
        }
        var notice = notice
        notice.detail = PolkaNotesFollowed.words(answer, text)
        let kept = await reopening.isKept(piece)
        if (sources.layers.working == nil) == piece.isDocument {
            reopening.goOn(piece)
            await materials.read()
            told = kept ? notice : unwritten
        } else {
            if call == .sourcesNotesRemove { mainRemoved = id }
            await reopening.reopen(piece, on: .again(at: nil, told: kept ? notice : unwritten), sameNotes: id == mainRemoved)
        }
        return kept
    }

    /// One change by music-core, in the piece's file at once, and the materials read again; false, told, where it was refused.
    @discardableResult
    private func change(_ call: PieceCore.Call, _ fields: [String: Any], in materials: PolkaPieceMaterials) async -> Bool {
        let sources = SourcesController(piece: materials.piece.id, file: materials.piece.file)
        let done = await sources.change(call, fields) != nil
        if done {
            await materials.read()
        } else {
            told = PolkaSessionNotice(text: sources.refusedInWords ? sources.status ?? "" : text["polkaMaterials.failed"])
        }
        return done
    }
}

/// The keeper's questions over whichever screen of the piece is on, and the system's picker of files.
struct PolkaMaterialsHost: ViewModifier {
    @ObservedObject var keeper: PolkaMaterialsKeeper
    @ObservedObject var library: LibraryModel

    func body(content: Content) -> some View {
        content
            .environment(\.polkaMaterialsKeeper, keeper)
            // As under the intake's dialogs (PolkaIntakeHost): the screen under a dialog is out of VoiceOver's reach.
            .accessibilityHidden(keeper.asking != nil)
            .overlay { if let asking = keeper.asking { dialog(asking) } }
            .fileImporter(isPresented: Binding(get: { keeper.picking != nil }, set: { if !$0 { keeper.closePicking() } }),
                          allowedContentTypes: keeper.picking == .recording ? [.audio] : [.pdf]) { [way = keeper.picking] picked in
                if case .success(let file) = picked, let way { Task { await keeper.picked(file, as: way) } }
            }
            .onChange(of: library.piece?.file) { _, _ in keeper.forget() }
    }

    @ViewBuilder private func dialog(_ asking: PolkaMaterialsKeeper.Asking) -> some View {
        let text = UIText.of(library.language), materials = asking.materials
        switch asking.what {
        case .name(let id, let name, let shown):
            PolkaNameDialog(title: text["polkaMaterials.name"], field: text["polkaPiece.name.field"], unnamed: shown,
                            action: text["polkaMaterials.rename"], text: text,
                            line: text["polkaMaterials.name.line"], initial: name, mayBeEmpty: true,
                            save: { name in Task { await keeper.rename(id, name, in: materials) } }, close: keeper.close)
        case .removeRecording(let recording):
            PolkaLibraryConfirm(title: text.format("polkaMaterials.recording.remove.title", recording.shown),
                                line: text["polkaMaterials.recording.remove.line" + (recording.notes.isEmpty ? "" : ".notes")],
                                action: text["polkaMaterials.recording.remove.done"], text: text,
                                confirm: { Task { await keeper.remove(recording, from: materials) } }, close: keeper.close)
        case .removeNotes(let notes):
            if let removing = asking.removing {
                PolkaRemoveNotesDialog(removing: notes, removing, of: materials, text: text, confirm: { Task { await keeper.remove(notes, from: materials) } }, close: keeper.close)
            }
        }
    }
}
