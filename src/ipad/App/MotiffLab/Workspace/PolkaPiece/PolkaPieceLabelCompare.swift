import SwiftUI

/// Two places of one label in different pieces (kit «Полка», «Метки приёмов»; canvas T-05; brief 4.11.11), over the notes' place on the
/// screen of the piece the chosen one is in: each under its piece's title with its own Play and «Открыть в пьесе», its notes at full strength. Nothing
/// says how the two are alike. The other piece is read and opened in music-core beside this one only to engrave its bars (LabelNotes),
/// closed as the view goes; its Play opens it with the same two (`PolkaPlacesBeside.listen`). Two places of one piece are compared (PolkaPieceCompare).
struct PolkaPieceLabelCompare: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var labels: PolkaPieceLabelsModel
    @ObservedObject var selection: SelectionModel
    let pair: PolkaLabelPair
    let links: PolkaLabelLinks
    let beside: PolkaPlacesBeside
    @StateObject private var notes: LabelNotes

    init(session: PolkaPieceSession, pair: PolkaLabelPair, links: PolkaLabelLinks, beside: PolkaPlacesBeside) {
        self.session = session
        labels = session.labels
        selection = session.score.selectionModel
        self.pair = pair
        self.links = links
        self.beside = beside
        _notes = StateObject(wrappedValue: LabelNotes(language: session.text.language))
    }

    var body: some View {
        PolkaLabelledPlaces(places: pair.places.map(shown), sounding: session.playing ? pair.places.firstIndex(where: isPlace) : nil,
                            unavailable: session.soundWaits, text: session.text, panels: session.tools.panels, paper: session.tools.paperTouched,
                            listen: { beside.listen($0, of: pair, links, in: session) }, open: { beside.open($0, of: pair, links, in: session) })
            .task(id: pair.places) {
                for place in pair.places where !own(place) {
                    if let file = links.catalogue.file(of: place.project) { notes.want(file) }
                }
            }
            // Asked again once the piece has its sound.
            .task(id: session.soundWaits == nil ? pair : nil) { await beside.playArrived(pair, in: session) }
            .onDisappear(perform: notes.close)
    }

    /// Whether a place is of the piece on the screen.
    private func own(_ place: LabelPlaceRef) -> Bool {
        links.catalogue.file(of: place.project) == session.piece.file
    }

    private func isPlace(_ place: LabelPlaceRef) -> Bool {
        own(place) && place.ticks == session.labels.placeTicks
    }

    /// A place as it is shown: its piece's title at once, its bars and its notes once they are read, of the screen's piece in the key
    /// shown, or of the one opened beside it.
    private func shown(_ place: LabelPlaceRef) -> PolkaLabelledPlace {
        guard let file = links.catalogue.file(of: place.project) else { return PolkaLabelledPlace(title: "") }
        let title = links.catalogue.library.entries.first { $0.url == file }?.title ?? ProjectFiles.title(of: file.lastPathComponent)
        let here = own(place)
        let read = here ? nil : notes.pieces[file]
        let bars = (here ? labels.places : read?.places)?.place(at: place.ticks)?.bars
        // The beats of a piece that is not on the screen are not read: its place goes by its bars (E-captions-1).
        return PolkaLabelledPlace(title: title, address: bars.map { here ? session.player.barBeats.address(of: place.ticks, bars: $0) : BarSpan(bars: $0) },
                                  piece: here ? session.piece.id : read?.open, semitones: here ? session.score.keyModel.shown : 0)
    }

    /// The top bar over them: «К списку», the way they were come by, the plate and the label.
    @MainActor
    static func header(_ pair: PolkaLabelPair, text: UIText, list: @escaping (String) -> Void) -> some View {
        PolkaPieceTopBar(title: pair.label, plate: text["polkaPiece.label.pair"],
                         way: .back(PolkaPanelBack(title: text["polkaPiece.label.toList"], spoken: text.format("polkaPiece.label.toList.spoken", pair.label)) { list(pair.label) })) { EmptyView() }
    }
}

/// A place of a label as it stands beside another: its piece's title, where it lies, and the piece open in music-core its notes are engraved
/// from in a key `semitones` from the written one; the address and the piece nil while they are being read.
struct PolkaLabelledPlace: Equatable {
    let title: String
    var address: BarSpan?
    var piece: Int32?
    var semitones = 0
}

/// Both places one under the other, each with its buttons. All but the notes and the buttons is empty paper, whose touch puts the panels away; while they are
/// away the buttons are too, and the names and the notes stay where they were.
struct PolkaLabelledPlaces: View {
    let places: [PolkaLabelledPlace]
    /// Which of them sounds.
    let sounding: Int?
    /// Why Play cannot act; nil when it can.
    let unavailable: String?
    let text: UIText
    @ObservedObject var panels: PolkaPanelsAway
    let paper: () -> Void
    let listen: (Int) -> Void
    let open: (Int) -> Void

    var body: some View {
        GeometryReader { room in
            ScrollView {
                VStack(alignment: .leading, spacing: PolkaSpace.xxl) {
                    ForEach(places.indices, id: \.self) { place($0) }
                }
                .padding(.horizontal, PolkaCompareMeasure.edge)
                .padding(.vertical, PolkaSpace.lg)
                .frame(maxWidth: .infinity, minHeight: room.size.height, alignment: .topLeading)
                .background { PolkaCleanPaper(touched: paper) }
                // All of it is the paper's or its own: a touch beside a button is the paper's, never both.
                .polkaListTouch(nil)
            }
            .accessibilityIdentifier("ml-compare")
        }
        .background(PolkaColor.page)
        .polkaOnPage()
    }

    private func place(_ index: Int) -> some View {
        let place = places[index]
        return VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: PolkaSpace.sm) {
                    play(index)
                    name(place).fixedSize()
                    Spacer(minLength: PolkaSpace.sm)
                    openInPiece(index)
                }
                VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                    HStack(spacing: PolkaSpace.sm) {
                        play(index)
                        name(place)
                    }
                    openInPiece(index)
                }
            }
            notes(place)
                // The notes are no paper: a touch of them does nothing.
                .contentShape(Rectangle())
                .onTapGesture {}
        }
    }

    private func name(_ place: PolkaLabelledPlace) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.sm) {
            Text(place.title).polkaText(PolkaType.titleItem.sized(PolkaCompareMeasure.title)).foregroundStyle(PolkaColor.ink)
            Text(place.address?.text ?? "").polkaText(PolkaType.body.bolder).foregroundStyle(PolkaColor.ink).monospacedDigit().fixedSize()
        }
        .lineLimit(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken(place))
        .accessibilityAddTraits(.isHeader)
        .modifier(PolkaPanelsAction(panels: panels, text: text))
        .allowsHitTesting(false)
    }

    private func openInPiece(_ index: Int) -> some View {
        Button { open(index) } label: {
            HStack(spacing: PolkaSpace.sm) {
                PolkaIcon(.right, size: PolkaMeasure.iconSmall)
                Text(text["polkaPiece.label.openInPiece"])
            }
        }
        .buttonStyle(.polka(.normal, place: .panel))
        .accessibilityLabel(text.format("polkaPiece.label.openInPiece.spoken", places[index].title))
        .accessibilityIdentifier("ml-compare-open")
        .polkaAway(panels.away)
    }

    private func spoken(_ place: PolkaLabelledPlace) -> String {
        [place.title, place.address?.words(text)].compactMap { $0 }.joined(separator: ", ")
    }

    private func play(_ index: Int) -> some View {
        let sounds = sounding == index
        let title = sounds ? text["polkaPiece.pause"] : text.format("polkaPiece.compare.listen", spoken(places[index]))
        return Button { listen(index) } label: {
            PolkaIcon(sounds ? .pause : .play, size: PolkaCompareMeasure.playIcon)
                .foregroundStyle(PolkaColor.ink)
                .frame(width: PolkaCompareMeasure.play, height: PolkaCompareMeasure.play)
                .overlay { Circle().strokeBorder(PolkaColor.ink, lineWidth: PolkaMeasure.selectedBorder) }
                .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaSize.touchMin / 2))
        .polkaUnavailable(unavailable)
        .accessibilityLabel(title)
        .help(title)
        .accessibilityIdentifier("ml-compare-play")
        .polkaAway(panels.away)
    }

    /// The place's bars across the width, once its piece is open in music-core.
    @ViewBuilder private func notes(_ place: PolkaLabelledPlace) -> some View {
        if let piece = place.piece, let bars = place.address?.bars {
            PolkaEngravedBars(piece: piece, bars: bars, semitones: place.semitones)
        } else {
            Color.clear.frame(maxWidth: .infinity).frame(height: PolkaSize.touchMin)
        }
    }
}
