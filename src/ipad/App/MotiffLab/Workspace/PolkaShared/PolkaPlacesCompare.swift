import SwiftUI

/// A place shown beside another (PolkaPlacesCompare): the piece open in music-core its notes are engraved from (nil
/// while it is being opened: its notes' room waits), its number or letter as the musician's hand writes it (none for
/// a labelled place), what it is («Фраза 2», its name, or for a labelled place its piece's title), where it lies and
/// the bars engraved for it, and what its Play is called. A labelled place (canvas T-05) says more: whose piece it is
/// (`detail`), and has «Открыть в пьесе» (`open`).
struct PolkaComparedPlace: Equatable {
    var piece: Int32?
    let number: String
    let title: String
    var detail: String?
    let ticks: Range<Double>
    let bars: ClosedRange<Int>
    let listen: String
    var open: String?
    /// The key its notes are shown in, as its piece's screen shows them; 0 for a piece that is not on the screen.
    var semitones = 0
}

extension PlacesCompareAnswer {
    /// Two places of an open piece compared bar by bar (`places.compare`); nil when music-core refuses.
    static func read(piece: Int32, _ first: Range<Double>, _ second: Range<Double>) async -> PlacesCompareAnswer? {
        func place(_ ticks: Range<Double>) -> [String: Any] { ["onset": Int(ticks.lowerBound), "end": Int(ticks.upperBound)] }
        let request = facadeRequest(["first": place(first), "second": place(second)])
        let answer = await MusicCore.run { PieceCore(piece: piece).send(.placesCompare, request) }
        return FacadeAnswer.decode(PlacesCompareAnswer.self, answer, of: "places.compare")
    }

    /// The bars of one place (the `second`, or the first) whose notes are other than their partner's, by their numbers.
    func other(second: Bool) -> [Int] {
        bars.compactMap { $0.same || $0.first == nil || $0.second == nil ? nil : second ? $0.second : $0.first }
    }

    /// The bars of one place that have no partner, the other place being the shorter.
    func alone(second: Bool) -> [Int] {
        bars.compactMap { bar in second ? (bar.first == nil ? bar.second : nil) : (bar.second == nil ? bar.first : nil) }
    }

    /// The bars to frame in one place's excerpt, which starts at bar `from`: every bar that is not the same, counted
    /// from 0 in the excerpt's order.
    func framed(second: Bool, from: Int) -> [Int] {
        (other(second: second) + alone(second: second)).map { $0 - from }.filter { $0 >= 0 }.sorted()
    }
}

/// Two places side by side (kit rules, «Знак своей фразы» and «Метки приёмов»; canvas F-07, B-21, T-05; brief 4.3.18,
/// 4.6.8, 4.11.11). Two of the musician's phrases or parts: each with its number by hand, what it is, its bars, its
/// own Play and its notes across the width, the bars whose notes are other than the place's beside it in a frame and
/// named under the notes; then the fact of where they differ, music-core's count alone (`places.compare`), with no
/// reading of why. Two places of one label (`choose` given), which may be of two pieces: each under its piece's title
/// with «Открыть в пьесе», its notes in a card that a touch chooses, the chosen one lit as the place is and named
/// «звучит», the other «коснитесь, чтобы выбрать»; no Play of their own (the chosen one plays from the shelf) and no
/// fact of how they are alike. One place is chosen and plays as any place does, and the screen's shelf shows it. The
/// screen gives the way out.
struct PolkaPlacesCompare: View {
    let places: [PolkaComparedPlace]
    /// The beat the piece's pickup starts on, for a place from the pickup («0.3–4», `barsSpan`); nil with none.
    let pickupBeat: Int?
    /// Which of the two is the screen's place now; nil for neither.
    let chosen: Int?
    let playing: Bool
    /// Why Play cannot act; nil when it can.
    let unavailable: String?
    let dark: Bool
    let text: UIText
    /// Play of a place pressed: chooses it and plays it, or pauses it.
    let listen: (Int) -> Void
    /// A labelled place touched: it becomes the screen's place. Nil for the musician's phrases, which Play chooses.
    var choose: ((Int) -> Void)?
    /// «Открыть в пьесе» of a labelled place.
    var open: ((Int) -> Void)?
    @State private var difference: PlacesCompareAnswer?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PolkaSpace.xl) {
                ForEach(places.indices, id: \.self) { index in
                    if choose == nil { place(index) } else { labelled(index) }
                }
                if let difference { fact(difference) }
            }
            .padding(PolkaSpace.xl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(PolkaColor.paper)
        .accessibilityIdentifier("ml-compare")
        .task(id: places) {
            difference = nil
            // The fact is of two places of one piece's phrases: a label's places stand with no reading of them.
            guard choose == nil, places.count == 2, let piece = places[0].piece, piece == places[1].piece else { return }
            difference = await PlacesCompareAnswer.read(piece: piece, places[0].ticks, places[1].ticks)
        }
    }

    private func place(_ index: Int) -> some View {
        let place = places[index]
        let sounding = playing && chosen == index
        let bars = barsSpan(place.bars.lowerBound, place.bars.upperBound, pickupBeat: pickupBeat)
        return VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.sm) {
                Text(place.number).polkaText(PolkaType.handMark).foregroundStyle(PolkaColor.pencil)
                Text(place.title).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
                Text(bars).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).monospacedDigit()
            }
            .lineLimit(1)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel([place.title, barsText(place.bars.lowerBound, place.bars.upperBound, text)].joined(separator: ", "))
            .accessibilityAddTraits(.isHeader)
            HStack(alignment: .center, spacing: PolkaSpace.lg) {
                Button { listen(index) } label: {
                    PolkaIcon(sounding ? .pause : .play, size: PolkaMeasure.iconLarge)
                        .foregroundStyle(sounding ? PolkaColor.onBrass : PolkaColor.ink)
                        .frame(width: PolkaMeasure.comparePlay, height: PolkaMeasure.comparePlay)
                        .background(sounding ? PolkaColor.brass : Color.clear, in: Circle())
                        .overlay { Circle().strokeBorder(sounding ? Color.clear : PolkaColor.ink, lineWidth: PolkaMeasure.selectedBorder) }
                }
                .buttonStyle(PolkaPressStyle(cornerRadius: PolkaMeasure.comparePlay / 2))
                .polkaUnavailable(unavailable)
                .accessibilityLabel(sounding ? text["polkaPiece.pause"] : place.listen)
                .help(sounding ? text["polkaPiece.pause"] : place.listen)
                .accessibilityIdentifier("ml-compare-play")
                VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                    notes(place, framed: difference?.framed(second: index == 1, from: place.bars.lowerBound) ?? [])
                    if let differs = difference.flatMap({ differs($0, second: index == 1) }) {
                        Text(differs.shown).polkaText(PolkaType.labelSm).foregroundStyle(PolkaColor.ink).monospacedDigit()
                            .accessibilityLabel(differs.spoken)
                    }
                }
            }
        }
    }

    /// The place's bars across the width, once its piece is open in music-core.
    @ViewBuilder private func notes(_ place: PolkaComparedPlace, framed: [Int] = []) -> some View {
        if let piece = place.piece {
            PolkaEngravedBars(piece: piece, bars: place.bars, framed: framed, semitones: place.semitones, dark: dark)
        } else {
            Color.clear.frame(maxWidth: .infinity, minHeight: PolkaSize.touchMin)
        }
    }

    /// A place of a label (canvas T-05): its piece's title, whose it is and its bars, with «Открыть в пьесе» at the
    /// row's end; under them its notes in a card that a touch chooses.
    private func labelled(_ index: Int) -> some View {
        let place = places[index]
        let on = chosen == index
        let bars = barsSpan(place.bars.lowerBound, place.bars.upperBound, pickupBeat: pickupBeat)
        let spoken = barsText(place.bars.lowerBound, place.bars.upperBound, text)
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.lg)
        return VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            PolkaFlow(spacing: PolkaSpace.md, lineSpacing: PolkaSpace.xs) {
                HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.md) {
                    Text(place.title).polkaText(PolkaType.titleItem).foregroundStyle(PolkaColor.ink)
                    if let detail = place.detail {
                        Text(detail).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                    }
                    Text(bars).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).monospacedDigit()
                }
                .lineLimit(1)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel([place.title, place.detail, spoken].compactMap { $0 }.joined(separator: ", "))
                .accessibilityAddTraits(.isHeader)
                if let open, let title = place.open {
                    Button { open(index) } label: {
                        HStack(spacing: PolkaSpace.sm) {
                            PolkaIcon(.right, size: PolkaMeasure.iconSmall)
                            Text(text["polkaPiece.label.openInPiece"])
                        }
                    }
                    .buttonStyle(.polka(.normal, place: .panel))
                    .accessibilityLabel(title)
                    .accessibilityIdentifier("ml-compare-open")
                }
            }
            Button { choose?(index) } label: {
                HStack(alignment: .center, spacing: PolkaSpace.md) {
                    Text(text[on ? "polkaPiece.label.sounds" : "polkaPiece.label.touchToChoose"])
                        .polkaText(PolkaType.labelSm).foregroundStyle(on ? PolkaColor.ink : PolkaColor.textMuted)
                        .multilineTextAlignment(.leading)
                        .frame(width: PolkaSize.reach + PolkaSpace.lg, alignment: .leading)
                    notes(place).allowsHitTesting(false)
                }
                .padding(PolkaSpace.md)
                .background(on ? PolkaColor.band : Color.clear, in: shape)
                .overlay {
                    if on {
                        shape.strokeBorder(PolkaColor.edge, lineWidth: PolkaMeasure.placeEdge)
                    } else {
                        shape.strokeBorder(PolkaColor.line, style: StrokeStyle(lineWidth: PolkaMeasure.controlBorderWidth,
                                                                              dash: [PolkaSpace.sm, PolkaSpace.xs]))
                    }
                }
                .contentShape(shape)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.lg))
            .accessibilityLabel(text.format("polkaPiece.label.choosePlace", place.title, spoken))
            .polkaSelected(on)
            .accessibilityIdentifier("ml-compare-place")
        }
    }

    /// «8.: ноты другие», «7–8: ноты другие · 9.: пары нет» (F-07; `barsList`), for VoiceOver «такт 8: ноты другие»,
    /// «такты 7, 8: ноты другие»; nil where every bar is the same.
    private func differs(_ difference: PlacesCompareAnswer, second: Bool) -> (shown: String, spoken: String)? {
        let kinds = [(difference.other(second: second), "polkaPiece.compare.other"), (difference.alone(second: second), "polkaPiece.compare.alone")]
            .filter { !$0.0.isEmpty }
        guard !kinds.isEmpty else { return nil }
        let shown = kinds.map { text.format($0.1, barsList($0.0, pickupBeat: pickupBeat)) }
        let spoken = kinds.map { text.format($0.0.count == 1 ? "\($0.1).bar" : "\($0.1).bars", $0.0.map(String.init).joined(separator: ", ")) }
        return (shown.joined(separator: " · "), spoken.joined(separator: ". "))
    }

    /// The fact of the two places: how many of their bars, paired in order, hold the same notes.
    private func fact(_ difference: PlacesCompareAnswer) -> some View {
        let all = difference.same == difference.bars.count
        let lead = all ? text["polkaPiece.compare.allSame"]
            : text.format("polkaPiece.compare.same", String(difference.same), String(difference.bars.count))
        return PolkaAnswerCard(.determined, title: text["polkaPiece.compare.where"], lead: lead,
                               basis: all ? nil : text["polkaPiece.compare.framed"]) { EmptyView() }
            .accessibilityIdentifier("ml-compare-fact")
    }
}
