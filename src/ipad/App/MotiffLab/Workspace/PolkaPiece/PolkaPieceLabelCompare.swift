import SwiftUI

/// Two places of one label side by side on the piece's screen (kit «Полка», «Метки приёмов»: «Два места рядом»;
/// canvas T-05; brief 4.11.11), in the shared view (PolkaPlacesCompare) over the notes' place, as two phrases stand
/// (PolkaPieceCompare): the strip and the shelf stay, and the chosen place is the screen's place, which plays from
/// the shelf. The places may be of two pieces: the screen is the chosen place's piece's, and the other piece is read
/// and opened in music-core beside it only to engrave its bars (LabelNotes), closed as the view goes. A touch of the
/// other place chooses it (in another piece, that piece opens with the same two); «Открыть в пьесе» shows a place in
/// its notes. Nothing says how the two are alike.
struct PolkaPieceLabelCompare: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var labels: PolkaPieceLabelsModel
    @ObservedObject var selection: SelectionModel
    let pair: PolkaLabelPair
    let catalogue: LabelCatalogue
    let dark: Bool
    let choose: (Int) -> Void
    let open: (Int) -> Void
    @StateObject private var notes: LabelNotes

    init(session: PolkaPieceSession, pair: PolkaLabelPair, catalogue: LabelCatalogue, dark: Bool,
         choose: @escaping (Int) -> Void, open: @escaping (Int) -> Void) {
        self.session = session
        labels = session.labels
        selection = session.score.selectionModel
        self.pair = pair
        self.catalogue = catalogue
        self.dark = dark
        self.choose = choose
        self.open = open
        _notes = StateObject(wrappedValue: LabelNotes(language: session.text.language))
    }

    var body: some View {
        let places = pair.places.compactMap(shown)
        Group {
            // Both or neither: a place's row is its number in the pair.
            if places.count == pair.places.count {
                PolkaPlacesCompare(places: places, pickupBeat: nil, chosen: pair.places.firstIndex { own($0) && $0.ticks == session.labels.placeTicks },
                                   playing: session.playing, unavailable: session.soundWaits, dark: dark, text: session.text,
                                   panels: session.tools.panels, paper: session.tools.paperTouched,
                                   listen: { _ in }, choose: choose, open: open)
            } else {
                PolkaColor.paper
            }
        }
        .task(id: pair.places) {
            for place in pair.places where !own(place) {
                if let file = catalogue.file(of: place.project) { notes.want(file) }
            }
        }
        .onDisappear(perform: notes.close)
    }

    /// Whether a place is of the piece on the screen.
    private func own(_ place: LabelPlaceRef) -> Bool {
        catalogue.file(of: place.project) == session.piece.file
    }

    /// A place as the shared view shows it, once its bars are known: its piece's title and composer, its bars, and
    /// the notes of its piece (the screen's, in the key shown, or the one opened beside it).
    private func shown(_ place: LabelPlaceRef) -> PolkaComparedPlace? {
        guard let file = catalogue.file(of: place.project) else { return nil }
        let entry = catalogue.library.entries.first { $0.url == file }
        let title = entry?.title ?? ProjectFiles.title(of: file.lastPathComponent)
        let text = session.text
        let here = file == session.piece.file
        let read = here ? nil : notes.pieces[file]
        guard let bars = (here ? labels.places : read?.places)?.place(at: place.ticks)?.bars else { return nil }
        return PolkaComparedPlace(piece: here ? session.piece.id : read?.open, number: "", title: title, detail: entry?.composer,
                                  ticks: place.ticks,
                                  // The beats of a piece that is not on the screen are not read: its place goes by its bars (E-captions-1).
                                  address: here ? session.player.barBeats.address(of: place.ticks, bars: bars) : BarSpan(bars: bars), listen: "",
                                  open: text.format("polkaPiece.label.openInPiece.spoken", title),
                                  semitones: here ? session.score.keyModel.shown : 0)
    }

    /// The top bar while two places of a label stand side by side: «К списку», «Два места рядом» and the label.
    @MainActor
    static func header(_ pair: PolkaLabelPair, text: UIText, back: @escaping () -> Void) -> some View {
        PolkaPieceTopBar(title: pair.label, plate: text["polkaPiece.label.pair"],
                         back: PolkaAction(title: text["polkaPiece.label.toList"], perform: back)) { EmptyView() }
    }
}
