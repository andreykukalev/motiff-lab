import SwiftUI

/// A place shown beside another (PolkaPlacesCompare): its number or letter as the musician's hand writes it, what it
/// is («Фраза 2», or its name), where it lies and the bars engraved for it, and what its Play is called.
struct PolkaComparedPlace: Equatable {
    let number: String
    let title: String
    let ticks: Range<Double>
    let bars: ClosedRange<Int>
    let listen: String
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

/// Two places side by side (kit rules, «Знак своей фразы»; canvas F-07, B-21; brief 4.3.18, 4.6.8): each with its
/// number by hand, what it is, its bars, its own Play and its notes across the width, the bars whose notes are other
/// than the place's beside it in a frame and named under the notes; then the fact of where they differ, music-core's
/// count alone (`places.compare`), with no reading of why. One place is chosen and plays as any place does: Play here
/// chooses it and starts it, and the screen's shelf shows it. The screen gives the way out.
struct PolkaPlacesCompare: View {
    let piece: Int32
    let places: [PolkaComparedPlace]
    /// The beat the piece's pickup starts on, for a place from the pickup («0.3–4», `barsSpan`); nil with none.
    let pickupBeat: Int?
    /// Which of the two is the screen's place now; nil for neither.
    let chosen: Int?
    let playing: Bool
    /// Why Play cannot act; nil when it can.
    let unavailable: String?
    let semitones: Int
    let dark: Bool
    let text: UIText
    /// Play of a place pressed: chooses it and plays it, or pauses it.
    let listen: (Int) -> Void
    @State private var difference: PlacesCompareAnswer?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PolkaSpace.xl) {
                ForEach(places.indices, id: \.self) { place($0) }
                if let difference { fact(difference) }
            }
            .padding(PolkaSpace.xl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(PolkaColor.paper)
        .accessibilityIdentifier("ml-compare")
        .task(id: places) {
            guard places.count == 2 else { return }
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
                    PolkaEngravedBars(piece: piece, bars: place.bars,
                                      framed: difference?.framed(second: index == 1, from: place.bars.lowerBound) ?? [],
                                      semitones: semitones, dark: dark)
                    if let differs = difference.flatMap({ differs($0, second: index == 1) }) {
                        Text(differs.shown).polkaText(PolkaType.labelSm).foregroundStyle(PolkaColor.ink).monospacedDigit()
                            .accessibilityLabel(differs.spoken)
                    }
                }
            }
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
