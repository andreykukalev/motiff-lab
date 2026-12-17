import SwiftUI

/// What a piece with notes and recordings shows on its screen (2.0 stage 2; brief 4.13.1, 4.13.5; canvas B-10 and the
/// part of B-75 for notes and recordings): the piece's recordings as music-core lists them (`sources.layers`), how its
/// working notes came, and which of them is on the screen, the notes (`shown` nil) or one recording. The piece's
/// screen owns it; the materials button of either top bar shows and changes it. The rest of B-75 (the scan, the
/// originals' files, «Своё», adding a material) comes with stage 7.
@MainActor
final class PolkaPieceMaterials: ObservableObject {
    let piece: OpenPiece
    let text = UIText.current
    /// The piece's recordings, as the sheet of sources orders them; empty until read, and for a piece with none.
    @Published private(set) var recordings: [SourceLayers.Original] = []
    /// How the working notes came (`SourceLayers.Notes.op`); nil until read.
    @Published private(set) var notesFrom: String?
    /// The recording on the screen, its id among the originals; nil while the notes show.
    @Published private(set) var shown: String?

    init(piece: OpenPiece) {
        self.piece = piece
    }

    /// The piece's recordings and notes read from music-core, as the screen appears.
    func read() async {
        let here = piece.own.map { OriginalSounds.ids(project: $0.id) } ?? []
        let request = facadeRequest(["device": "ipad", "here": here])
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
    /// answer, `PolkaRecordingSession.appeared`). Changes `shown`.
    func show(recording id: String) {
        guard shown != id, recordings.contains(where: { $0.id == id }) else { return }
        PolkaSpeed.beginOpening(PolkaSpeed.viewSwitch)
        shown = id
    }

    /// «К нотам», or the notes chosen in the menu: the notes are where they were. Changes `shown`.
    func showNotes() {
        guard shown != nil else { return }
        PolkaSpeed.untilDrawn(PolkaSpeed.viewSwitch)
        shown = nil
        #if DEBUG
        // The UI tests' probe reads the notes' screen again: the recording's session named itself as it appeared.
        ScreensProbe.latest = "score"
        #endif
    }

    /// The notes by how they came (B-75): «Ноты из файла», «Ноты по скану», «Ноты по записи», else «Ноты».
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

/// The materials button of a piece screen's top bar (canvas B-10: the layers, what is on the screen, an arrow down),
/// only in a piece with a recording beside its notes, and its short menu (the part of B-75 for stage 2): the notes and
/// the recordings, the one on the screen chosen. Choosing a recording shows it in place of the notes, inside the same
/// piece; choosing the notes brings them back where they were.
struct PolkaMaterialsButton: View {
    @ObservedObject var materials: PolkaPieceMaterials
    @State private var open = false

    var body: some View {
        if materials.offered {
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
            .buttonStyle(PolkaPressStyle(surface: .paper))
            .accessibilityLabel(text.format("polkaPiece.materials.spoken", materials.shownName))
            .accessibilityInputLabels([materials.shownName])
            .accessibilityIdentifier("ml-materials")
            .polkaPopover(isPresented: $open) {
                menu.frame(width: PolkaSize.panelWidth)
            }
        }
    }

    private var menu: some View {
        let text = materials.text
        return VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            heading(text["polkaPiece.materials.notes"])
            PolkaChoiceRow(title: materials.notesName, detail: text["polkaPiece.materials.working"], chosen: materials.shown == nil) {
                open = false
                materials.showNotes()
            }
            .accessibilityIdentifier("ml-materials-notes")
            heading(text["polkaPiece.materials.originals"])
            ForEach(materials.recordings) { recording in
                PolkaChoiceRow(title: recording.shown, detail: materials.detail(of: recording), chosen: materials.shown == recording.id) {
                    open = false
                    materials.show(recording: recording.id)
                }
                .accessibilityIdentifier("ml-materials-recording")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["polkaPiece.materials"])
    }

    private func heading(_ words: String) -> some View {
        Text(words).polkaText(PolkaType.overline).foregroundStyle(PolkaColor.textMuted)
            .padding(.horizontal, PolkaSpace.sm)
            .accessibilityAddTraits(.isHeader)
    }
}
