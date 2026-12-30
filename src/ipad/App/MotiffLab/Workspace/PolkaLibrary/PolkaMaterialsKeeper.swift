import PDFKit
import SwiftUI

/// What changes the materials of the open piece (PolkaMaterialsKeeping; canvas B-76, B-124; brief 4.13.7): a name, a place in the list of
/// sources, a recording removed and brought back, other notes the main ones, a material added. Each change is music-core's, saved in the
/// piece's file at once; what cannot be done is told on the piece's line (`told`), and what was removed, with the way back. The library's
/// root owns it: its questions stand over whichever screen of the piece is on (PolkaMaterialsHost), and adding may open the piece again.
@MainActor
final class PolkaMaterialsKeeper: ObservableObject, PolkaMaterialsKeeping {
    struct Asking {
        let what: PolkaMaterialsAsked
        let materials: PolkaPieceMaterials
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
    /// The recording removed last and the materials it was among, for «Вернуть».
    private var removed: (id: String, materials: PolkaPieceMaterials)?
    private var text: UIText { UIText.of(library.language) }

    init(library: LibraryModel, mainNotes: PolkaMainNotes, intake: PolkaIntake = .shared) {
        (self.library, self.mainNotes, self.intake) = (library, mainNotes, intake)
    }

    // MARK: - What the panel asks for

    func ask(_ asked: PolkaMaterialsAsked, of materials: PolkaPieceMaterials) {
        guard materials.piece.triesChange() else { return }
        asking = Asking(what: asked, materials: materials)
    }

    func list(_ id: String, _ listed: Bool, in materials: PolkaPieceMaterials) {
        guard materials.piece.triesChange() else { return }
        Task { await change(.sourcesViewHide, ["id": id, "hidden": !listed], in: materials) }
    }

    func makeMain(_ notes: SourceLayers.Notes, in materials: PolkaPieceMaterials) {
        guard materials.piece.triesChange(), let main = mainNotes.reopening.notes else { return }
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
        Task {
            guard await change(.sourcesOriginalRestore, ["id": removed.id, "now": SourcesController.now()], in: removed.materials) else { return }
            told = PolkaSessionNotice(text: text["polkaMaterials.recording.back"])
        }
    }

    // MARK: - What the musician answers

    func close() {
        asking = nil
    }

    func closePicking() {
        picking = nil
    }

    /// Another piece, or none, is on the screen: nothing of the one before is asked or brought back.
    func forget() {
        (asking, picking, removed) = (nil, nil, nil)
    }

    /// `name` for the original or the notes `id`; blank, the name of its file is shown again.
    func rename(_ id: String, _ name: String, in materials: PolkaPieceMaterials) async {
        await change(.sourcesRename, ["id": id, "name": name], in: materials)
    }

    /// The recording taken out of the piece; the notes made from it stay.
    func remove(_ recording: SourceLayers.Original, from materials: PolkaPieceMaterials) async {
        guard await change(.sourcesOriginalRemove, ["id": recording.id, "withNotes": false, "now": SourcesController.now()], in: materials) else { return }
        removed = (recording.id, materials)
        told = PolkaSessionNotice(text: text.format("polkaMaterials.recording.removed", recording.shown), offer: .bringMaterialBack)
    }

    /// The file picked for a way to add, taken into the piece on the screen.
    func picked(_ url: URL, as way: PolkaMaterialWay) async {
        guard let piece = library.piece, let file = piece.file else { return }
        if way == .pdf { await addPdf(url, to: piece, file) } else { await intake.take(url, to: file, in: library) }
    }

    /// The piece's PDF, where it had none: the piece opens again with it beside its notes, or as a PDF with its recording.
    private func addPdf(_ url: URL, to piece: OpenPiece, _ file: URL) async {
        let sources = SourcesController(piece: piece.id, file: file), reopening = mainNotes.reopening
        guard let data = await sources.read(picked: url) else {
            return told = PolkaSessionNotice(text: text["polkaPdf.away.unread"], detail: text["polkaLibrary.told.again"])
        }
        guard OpenPiece.readablePdf(data) != nil else {
            let key = "polkaLibrary.pdfNotAdded." + (PDFDocument(data: data)?.isLocked == true ? "locked" : "damaged")
            return told = PolkaSessionNotice(text: text[key], detail: text[key + ".todo"])
        }
        // Meanwhile another piece may have come on the screen.
        guard library.piece?.id == piece.id, await sources.refresh() else { return }
        await reopening.rest(piece)
        guard await reopening.isKept(piece) else { return notKept(piece) }
        await sources.addPages(data, fileName: url.lastPathComponent, kind: "pdf")
        guard sources.status == nil, await reopening.isKept(piece) else { return notKept(piece) }
        await reopening.reopen(piece, on: .again(at: nil, told: PolkaSessionNotice(text: text.format("polkaMaterials.pdf.added", url.lastPathComponent))))
    }

    private func notKept(_ piece: OpenPiece) {
        mainNotes.reopening.goOn(piece)
        told = PolkaSessionNotice(text: text["polkaRecording.saved.told.failed"], detail: text["polkaRecording.saved.told.failed.more"])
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
            PolkaNameDialog(title: text["polkaMaterials.name"], placeholder: shown, action: text["polkaMaterials.rename"], text: text,
                            line: text["polkaMaterials.name.line"], initial: name, mayBeEmpty: true,
                            save: { name in Task { await keeper.rename(id, name, in: materials) } }, close: keeper.close)
        case .removeRecording(let recording):
            PolkaLibraryConfirm(title: text.format("polkaMaterials.recording.remove.title", recording.shown),
                                line: text["polkaMaterials.recording.remove.line" + (recording.notes.isEmpty ? "" : ".notes")],
                                action: text["polkaMaterials.recording.remove.done"], text: text,
                                confirm: { Task { await keeper.remove(recording, from: materials) } }, close: keeper.close)
        }
    }
}
