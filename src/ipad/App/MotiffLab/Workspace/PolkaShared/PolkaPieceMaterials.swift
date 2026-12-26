import SwiftUI

/// What a piece with notes and recordings shows on its screen (2.0 stage 2; brief 4.13.1, 4.13.5; canvas B-10 and the
/// part of B-75 for notes and recordings; PS-12): the piece's recordings as music-core lists them (`sources.layers`), its
/// PDF, how its working notes came, and which of them is on the screen (`on`). The piece's screen owns it; «PDF | Ноты»
/// (PolkaSourceSwitch) and the materials button of a top bar show and change it. The rest of B-75 (the scan, the
/// originals' files, «Своё», adding a material) comes with stage 7.
@MainActor
final class PolkaPieceMaterials: ObservableObject {
    /// What of the piece can be on its screen: its working notes, its PDF's pages or one of its recordings, by its id
    /// among the originals.
    enum Source: Equatable {
        case notes, pdf
        case recording(String)
    }

    let piece: OpenPiece
    /// Which bars the pages of the PDF kept in the piece have, roughly; nil for a piece with no PDF beside its notes.
    let pages: PageMap?
    let text = UIText.current
    /// The piece's recordings, as the sheet of sources orders them; empty until read, and for a piece with none.
    @Published private(set) var recordings: [SourceLayers.Original] = []
    /// How the working notes came (`SourceLayers.Notes.op`); nil until read.
    @Published private(set) var notesFrom: String?
    @Published private(set) var on: Source
    /// Awaited before the PDF comes on the screen, for its pages to open where the notes are (PolkaPdfBeside).
    var opensPdf: () async -> Void = {}
    /// Awaited before the notes come back from the PDF, for them to be where its pages were turned to (PolkaPdfBeside).
    var leavesPdf: () async -> Void = {}
    /// The PDF is on its way over the notes, or they back from it.
    private var switching = false

    /// The recording on the screen, its id among the originals; nil while it shows none.
    var shown: String? {
        if case .recording(let id) = on { id } else { nil }
    }

    /// `on`: what the piece opens on, the notes where it has no PDF beside them.
    init(piece: OpenPiece, on: Source = .notes) {
        self.piece = piece
        pages = piece.own.flatMap { $0.hasNotes && $0.document ? PageMap(starts: $0.documentPages) : nil }
        self.on = on == .pdf && pages == nil ? .notes : on
    }

    /// The piece's recordings and notes read from music-core, once the notes have landed (PolkaPieceScreen).
    func read() async {
        let request = OriginalSounds.request(project: piece.own?.id)
        guard let layers = await PieceCore(piece: piece.id).sourceLayers(request).value.map(SourceLayers.init) else { return }
        take(layers)
    }

    /// The layers as read: the recordings that are neither removed nor hidden, and the working notes' origin.
    func take(_ layers: SourceLayers) {
        recordings = layers.originals.filter { $0.isRecording && !$0.isRemoved && !$0.hidden }
        notesFrom = layers.notes.first { $0.id == layers.working }?.op
    }

    /// The button stands in the top bar of a piece that has a recording beside its notes.
    var offered: Bool {
        !recordings.isEmpty
    }

    /// A recording chosen in the menu: its screen opens over the notes (the speed mark runs until its Play can
    /// answer, `PolkaRecordingSession.appeared`). Changes `on`.
    func show(recording id: String) {
        guard shown != id, recordings.contains(where: { $0.id == id }) else { return }
        PolkaSpeed.beginOpening(PolkaSpeed.viewSwitch)
        on = .recording(id)
    }

    /// «PDF» chosen: its pages come over the notes, where the notes are (`opensPdf`; the speed mark runs until they are
    /// at rest, `PolkaPdfSession`); asked again on the way, nothing more. Changes `on`.
    func showPdf() {
        guard pages != nil, on != .pdf, !switching else { return }
        PolkaSpeed.beginOpening(PolkaSpeed.viewSwitch)
        switching = true
        let from = on
        Task {
            await opensPdf()
            switching = false
            // A recording chosen on the way stays.
            if on == from { on = .pdf }
        }
    }

    /// «К нотам», «Ноты», or the notes chosen in the menu: the notes are where they were, after the PDF where its pages
    /// were turned to; asked again on the way, nothing more. Changes `on`.
    func showNotes() {
        guard on != .notes, !switching else { return }
        guard on == .pdf else {
            PolkaSpeed.untilDrawn(PolkaSpeed.viewSwitch)
            return uncover()
        }
        let mark = PolkaSpeed.begin(PolkaSpeed.viewSwitch)
        switching = true
        Task {
            await leavesPdf()
            switching = false
            uncover()
            DispatchQueue.main.async { PolkaSpeed.end(PolkaSpeed.viewSwitch, mark) }
        }
    }

    private func uncover() {
        on = .notes
        #if DEBUG
        // The UI tests' probe reads the notes' screen again: what stood over it named itself as it appeared.
        ScreensProbe.latest = "score"
        #endif
    }

    /// The notes by how they came (B-75): «Ноты из файла», «Ноты из PDF», «Ноты по записи», else «Ноты».
    var notesName: String {
        switch notesFrom {
        case "import": text["polkaPiece.materials.notes.file"]
        case "pdfRecognition": text["polkaPiece.materials.notes.scan"]
        case "audioRecognition": text["polkaPiece.materials.notes.recording"]
        default: text["polkaPiece.materials.notes"]
        }
    }

    /// A recording as the button names it (B-10): «Запись» for the piece's one, «Запись «Концерт в зале»» among several.
    func name(of recording: SourceLayers.Original) -> String {
        recordings.count > 1 ? text.format("polkaPiece.materials.recording.named", recording.shown) : text["polkaRecording.badge"]
    }

    /// What is on the screen, in the button's words.
    var shownName: String {
        recordings.first { $0.id == shown }.map(name(of:)) ?? notesName
    }

    /// Under a recording's name in the menu: «Запись · 2:41», and that its sound is not on this iPad when it is not.
    func detail(of recording: SourceLayers.Original) -> String {
        let caption = SourceLayers.caption(of: recording, text)
        return recording.isHere ? caption : caption + " · " + text["polkaRecording.missing.short"]
    }
}

/// The source's button of a top bar (canvas R-01, B-10: the layers, what is on the screen, an arrow down), only while
/// a source that is not the piece's main one is open (Andrei's answer 7 of 21.12): on a recording's screen of a piece
/// with notes. It opens the piece's sources (PolkaMaterialsList); from the notes they are chosen in «Ещё».
struct PolkaMaterialsButton: View {
    @ObservedObject var materials: PolkaPieceMaterials
    @State private var open = false

    var body: some View {
        if materials.offered, materials.shown != nil {
            let text = materials.text
            Button {
                PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
                open = true
            } label: {
                HStack(spacing: PolkaSpace.xs) {
                    PolkaIcon(.layers)
                    Text(materials.shownName).polkaText(PolkaType.label).lineLimit(1)
                    PolkaIcon(.down, size: PolkaMeasure.iconSmall)
                }
                .padding(.horizontal, PolkaSpace.sm)
                .frame(minHeight: PolkaSize.touchMin)
            }
            .buttonStyle(PolkaPressStyle())
            .accessibilityLabel(text.format("polkaPiece.materials.spoken", materials.shownName))
            .accessibilityInputLabels([materials.shownName])
            .accessibilityIdentifier("ml-materials")
            .polkaPopover(isPresented: $open) {
                PolkaMaterialsList(materials: materials) { open = false }.frame(width: PolkaSize.panelWidth)
            }
        }
    }
}

/// The piece's sources to choose from (the part of B-75 for stage 2): the notes, the PDF and the recordings, the one on the
/// screen chosen; in the source's button's menu and in the notes' «Ещё». Choosing a recording shows it in place of
/// the notes, inside the same piece; choosing the notes brings them back where they were. `close` closes what holds it.
struct PolkaMaterialsList: View {
    @ObservedObject var materials: PolkaPieceMaterials
    let close: () -> Void

    var body: some View {
        let text = materials.text
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            PolkaMoreHeading(words: text["polkaPiece.materials.notes"])
            PolkaChoiceRow(title: materials.notesName, detail: text["polkaPiece.materials.working"], chosen: materials.on == .notes) {
                close()
                materials.showNotes()
            }
            .accessibilityIdentifier("ml-materials-notes")
            PolkaMoreHeading(words: text["polkaPiece.materials.originals"])
            if materials.pages != nil {
                PolkaChoiceRow(title: text["polkaPiece.materials.pdf"], chosen: materials.on == .pdf) {
                    close()
                    materials.showPdf()
                }
                .accessibilityIdentifier("ml-materials-pdf")
            }
            ForEach(materials.recordings) { recording in
                PolkaChoiceRow(title: recording.shown, detail: materials.detail(of: recording), chosen: materials.shown == recording.id) {
                    close()
                    materials.show(recording: recording.id)
                }
                .accessibilityIdentifier("ml-materials-recording")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["polkaPiece.materials"])
    }
}
