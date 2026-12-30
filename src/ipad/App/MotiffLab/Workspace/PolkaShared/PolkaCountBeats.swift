import SwiftUI

/// The counts whose beats show at the top of a piece's screen: the notes' and a take's (brief 4.4.16).
@MainActor
struct PolkaCounting {
    let notes: CountInBeats
    let take: CountInBeats

    /// Where nothing is counted, a PDF's screen: the metronome's dots alone.
    static let nothing = PolkaCounting(notes: CountInBeats(), take: CountInBeats())
}

/// The bar's `paper` over the title while the beats stand in its place (canvas PS-06, NE-10): nothing moves, and the title is
/// back as they go. A touch goes through it, so a title that opens the piece's sources still does.
struct PolkaBeatsCover: View {
    @ObservedObject var notes: CountInBeats
    @ObservedObject var take: CountInBeats
    /// Something else stands there, over which only a count comes: the pencil's capsule.
    var taken = false
    @ObservedObject private var dots = Metronome.shared.dots

    var body: some View {
        if notes.shown != nil || take.shown != nil || (!taken && dots.shown != nil) {
            PolkaColor.paper.frame(height: PolkaSize.topbar)
                .transaction { $0.animation = nil }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

/// A count's beats show at the top of the screen, for the frame round the notes, which keeps their place free (PolkaPieceFrame).
struct PolkaCountShows: PreferenceKey {
    static let defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

/// The beats at the top of a piece's screen (kit rules, «Отсчёт», «Метроном»): those of a count while one goes, the dots of
/// the bar while the metronome is on, on a plate of `paper` of their own, for with the panels away they lie on the page. Not
/// VoiceOver's, for the beats sound (brief 4.4.16); with no animation at all.
struct PolkaTopBeats: View {
    @ObservedObject var notes: CountInBeats
    @ObservedObject var take: CountInBeats
    /// Something else stands there, over which only a count comes: the pencil's capsule.
    var taken = false
    @ObservedObject private var dots = Metronome.shared.dots

    init(_ counting: PolkaCounting?, taken: Bool = false) {
        notes = (counting ?? .nothing).notes
        take = (counting ?? .nothing).take
        self.taken = taken
    }

    var body: some View {
        ZStack {
            if let count = notes.shown ?? take.shown {
                PolkaCountBeats(shown: count).modifier(Plate())
            } else if !taken, let dots = dots.shown {
                PolkaBeatDots(shown: dots).modifier(Plate())
            }
        }
        .transaction { $0.animation = nil }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .preference(key: PolkaCountShows.self, value: notes.shown != nil || take.shown != nil)
    }

    private struct Plate: ViewModifier {
        func body(content: Content) -> some View {
            content.padding(.horizontal, PolkaSpace.xs).background(PolkaColor.paper, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
        }
    }
}

/// «1 2 3 | 1 2 ♫»: every beat in a cell of its own, so none moves as the count goes; the one sounding large on a brass
/// plate, a line between the bars, a small dot between two beats longer than a second, and where the music comes in inside a
/// bar a note on its beat (canvas IN-24…IN-26). Where they do not all fit, the bar being counted, then its sounding beat alone.
struct PolkaCountBeats: View {
    let shown: CountInBeats.Shown

    /// The count's beats bar by bar, as indexes into it.
    static func bars(of count: CountIn) -> [[Int]] {
        count.beats.indices.reduce(into: []) { bars, index in
            if count.beats[index].number == 1 || bars.isEmpty { bars.append([]) }
            bars[bars.count - 1].append(index)
        }
    }

    var body: some View {
        let bars = Self.bars(of: shown.count)
        let now = shown.sounding ?? 0
        ViewThatFits(in: .horizontal) {
            row(bars)
            row(bars.filter { $0.contains(now) })
            row([[now]])
        }
    }

    private func row(_ bars: [[Int]]) -> some View {
        let last = shown.count.beats.count - 1
        return HStack(spacing: PolkaSpace.sm) {
            ForEach(bars, id: \.self) { bar in
                if bar != bars.first {
                    Rectangle().fill(PolkaColor.controlBorder)
                        .frame(width: PolkaCountMeasure.barLineWidth, height: PolkaCountMeasure.beat)
                }
                HStack(spacing: PolkaSpace.xs) {
                    ForEach(bar, id: \.self) { index in
                        beat(index)
                        if shown.count.halved, index != last || shown.count.entersInside {
                            Circle().fill(PolkaColor.controlBorder).frame(width: PolkaCountMeasure.half, height: PolkaCountMeasure.half)
                        }
                    }
                    if shown.count.entersInside, bar.contains(last) { entry }
                }
            }
        }
        .fixedSize()
    }

    private func beat(_ index: Int) -> some View {
        let sounds = index == shown.sounding
        let face = PolkaType.speedValue.sized(sounds ? PolkaCountMeasure.beatSounding : PolkaCountMeasure.beat)
        return Text(String(shown.count.beats[index].number))
            .font(face.fixedFont).monospacedDigit()
            .foregroundStyle(sounds ? PolkaColor.onBrass : PolkaColor.textMuted)
            .frame(width: PolkaSize.control, height: PolkaSize.control)
            .background(sounds ? PolkaColor.brass : Color.clear, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
    }

    /// The beat the music comes in on: a note, not a number.
    private var entry: some View {
        PolkaIcon(.note, size: PolkaMeasure.iconMedium).foregroundStyle(PolkaColor.ink)
            .frame(width: PolkaSize.beatCell, height: PolkaSize.beatCell)
            .overlay { Circle().strokeBorder(PolkaColor.edge, lineWidth: PolkaCountMeasure.rim) }
            .frame(width: PolkaSize.control, height: PolkaSize.control)
    }
}

/// The bar's beats as dots (canvas NE-10, NE-11, NE-13), a cell each: the first larger, the one heard brass in an `edge` rim
/// until the next; in a bar that does not click all hollow. Where they do not fit, their cells are closer, then the beat heard
/// stands alone.
struct PolkaBeatDots: View {
    let shown: MetronomeDots.Shown

    var body: some View {
        ViewThatFits(in: .horizontal) {
            row(0..<shown.beats, cell: PolkaSize.beatCell)
            row(0..<shown.beats, cell: PolkaSize.beatNowFirst)
            row((shown.now ?? 0)..<(shown.now ?? 0) + 1, cell: PolkaSize.beatCell)
        }
    }

    private func row(_ beats: Range<Int>, cell: CGFloat) -> some View {
        HStack(spacing: 0) {
            ForEach(beats, id: \.self) { dot($0).frame(width: cell, height: PolkaSize.touchMin) }
        }
        .fixedSize()
    }

    private func dot(_ beat: Int) -> some View {
        let first = beat == 0, now = beat == shown.now
        let size = now ? (first ? PolkaSize.beatNowFirst : PolkaSize.beatNow) : first ? PolkaSize.beatFirst : PolkaSize.beatRest
        return Circle().fill(now ? PolkaColor.brass : shown.silent ? Color.clear : PolkaColor.controlBorder)
            .overlay {
                Circle().strokeBorder(now ? PolkaColor.edge : shown.silent ? PolkaColor.controlBorder : Color.clear,
                                      lineWidth: now ? PolkaCountMeasure.rim : PolkaCountMeasure.ring)
            }
            .frame(width: size, height: size)
    }
}
