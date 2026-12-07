import SwiftUI

/// «Знакомство» in the hint strip under the bar (v1.15, `PieceIntro`): what the piece is in numbers, music-core's («4
/// раздела, 12 фраз. Новых тактов около 41 из 106, остальное повторы.»), where its work is, each place by its role in the
/// form with its bars after it, small («Работа: Середина раздела B · такты 31–37.», Andrei 2026-12-07 20:53Z), and
/// the ways in: «Целиком» plays it from the start, «Карта пьесы», «С фразы 1» and «Я её знаю», which closes it as its ✕
/// does. The first hints win while any is left on Für Elise (`hints`); none of it in concert mode, which has no strips, in
/// «Фокус» or on a view shown over the piece (the screen leaves it out there, `topStrip`). It goes at the first selection.
struct PieceIntroStrip: View {
    @ObservedObject var intro: PieceIntro
    /// Für Elise's first hints, which stand here first while any is left (`onExample`).
    @ObservedObject var hints: FirstHints
    let onExample: Bool
    /// The piece's map, for its numbers and its work (`ContentsController.map`, read as the piece opened).
    @ObservedObject var contents: ContentsController
    @ObservedObject var selectionModel: SelectionModel
    let text: UIText
    /// The map is being worked out (E-dna-1): «Карта пьесы» is dimmed meanwhile.
    let mapOpening: Bool
    let playWhole: () -> Void
    let openMap: () -> Void
    let select: (SelectionNext.Target) -> Void

    var body: some View {
        if intro.offered, !(onExample && hints.current != nil) {
            HintStripRow(icon: "dna", closeLabel: text["intro.close"], closeId: "ml-intro-close", close: { intro.finish() }) {
                VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
                    words
                    buttons
                }
            }
            // Shown once a file on this iPad (the brief's part 3); gone at the first selection (E-doors-12).
            .onAppear { intro.keepShown() }
            .onChange(of: selectionModel.selection != nil, initial: true) { _, on in if on { intro.finish() } }
        }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
            Text(text["intro.title"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
            ForEach(Self.lines(contents.map, phrases: selectionModel.phrases?.units.count ?? 0, text: text), id: \.self) { line in
                Text(line).dsType(.label).foregroundStyle(Color.ds("ink")).fixedSize(horizontal: false, vertical: true)
            }
            let work = Self.work(contents.map, text: text)
            if !work.isEmpty {
                work.reduce(Text("")) { line, bit in line + (bit.small ? DnaIntro.small(bit.words) : Text(bit.words)) }
                    .dsType(.label).foregroundStyle(Color.ds("ink")).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("ml-intro")
    }

    /// The ways in on one row where it has room, else two.
    private var buttons: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: CGFloat.ds("s-1")) { ways }
            VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) { ways }
        }
    }

    @ViewBuilder private var ways: some View {
        wordItem("play", text["intro.whole"], action: playWhole)
            .accessibilityIdentifier("ml-intro-whole")
        wordItem("dna", text["dna.title"], action: openMap)
            .disabled(mapOpening)
            .accessibilityIdentifier("ml-intro-map")
        if let first = selectionModel.phrases?.units.first {
            wordItem("phrases", text.format("doors.fromPhrase", String(first.number))) {
                select(.span(first.selectableOnset..<first.selectableEnd))
            }
            .accessibilityIdentifier("ml-intro-phrase")
        }
        wordItem("check", text["intro.known"]) { intro.finish() }
            .accessibilityIdentifier("ml-intro-known")
    }

    /// The line's words (`PieceIntroTests`): its sections and phrases, the new bars where repeats are counted (not for notes
    /// heard in a recording); each left out where music-core says nothing of it. The work's places follow (`work`).
    static func lines(_ map: DnaMap?, phrases: Int, text: UIText) -> [String] {
        var counts: [String] = []
        if let sections = map?.sectionCount, sections > 0 { counts.append(text.count("intro.sections", sections)) }
        if phrases > 0 { counts.append(text.count("intro.phrases", phrases)) }
        var facts: [String] = []
        if let first = counts.first {
            facts.append(counts.count > 1 ? text.format("intro.both", first, counts[1]) : text.format("intro.single", first))
        }
        if let map, map.repeatsCounted, map.barCount > 0 {
            facts.append(text.format("intro.new", String(map.newBarCount), String(map.barCount)))
        }
        return facts.isEmpty ? [] : [facts.joined(separator: " ")]
    }

    /// A piece of the work line: words in the line's type, or a place's bars after its role, small (`DnaIntro.small`).
    struct Bit: Equatable {
        var words: String
        var small = false
    }

    /// The work line (`PieceIntroTests`): «Работа:», then each main place music-core names by its role in the form, its bars
    /// after it, small; its bars alone where the piece has no form. Empty where music-core names no main place.
    static func work(_ map: DnaMap?, text: UIText) -> [Bit] {
        guard let places = map?.work?.main, !places.isEmpty else { return [] }
        var bits = [Bit(words: text["intro.work"] + " ")]
        for (index, place) in places.enumerated() {
            // A role may hold a comma («Конец раздела B, перед возвращением A»): named places stand apart by semicolons.
            if index > 0 { bits.append(Bit(words: place.place.isEmpty ? ", " : "; ")) }
            let bars = barsText(place.firstBar, place.lastBar, text)
            bits += place.place.isEmpty ? [Bit(words: bars)] : [Bit(words: place.place), Bit(words: bars, small: true)]
        }
        return bits + [Bit(words: ".")]
    }
}
