import SwiftUI

/// The counts whose beats show on a piece's screen: the notes' and a take's (brief 4.4.16).
@MainActor
struct PolkaCounting {
    let notes: CountInBeats
    let take: CountInBeats

    /// Where nothing is counted, a PDF with no notes: the metronome's dots alone.
    static let nothing = PolkaCounting(notes: CountInBeats(), take: CountInBeats())
}

/// Where the beats of a count and of the metronome stand, which gives their sizes: on the shelf (canvas IN-24, NE-10), or in the
/// capsule at the sheet's foot while the panels are away (BP-09, NE-11).
enum PolkaBeatsPlace {
    case shelf, sheet

    var beat: CGFloat { self == .shelf ? PolkaCountMeasure.beat : PolkaCountMeasure.sheetBeat }
    var beatSounding: CGFloat { self == .shelf ? PolkaCountMeasure.beatSounding : PolkaCountMeasure.sheetBeatSounding }
    var gap: CGFloat { self == .shelf ? PolkaCountMeasure.gap : PolkaCountMeasure.sheetGap }
    var dotFirst: CGFloat { self == .shelf ? PolkaCountMeasure.dotFirst : PolkaCountMeasure.sheetDotFirst }
    var dotRest: CGFloat { self == .shelf ? PolkaCountMeasure.dotRest : PolkaCountMeasure.sheetDotRest }
    var dotNow: CGFloat { self == .shelf ? PolkaCountMeasure.dotNow : PolkaCountMeasure.sheetDotNow }
    var dotGap: CGFloat { self == .shelf ? PolkaCountMeasure.dotGap : PolkaCountMeasure.sheetDotGap }
}

/// The count before the music in the middle of the shelf, over the place, which is back as the music comes in (canvas IN-24): nothing
/// moves. Not VoiceOver's, for the beats sound (brief 4.4.16); with no animation at all.
struct PolkaCountOverPlace: ViewModifier {
    @ObservedObject private var notes: CountInBeats
    @ObservedObject private var take: CountInBeats

    init(_ counting: PolkaCounting) {
        notes = counting.notes
        take = counting.take
    }

    func body(content: Content) -> some View {
        let count = notes.shown ?? take.shown
        content
            .opacity(count == nil ? 1 : 0)
            .allowsHitTesting(count == nil)
            .overlay {
                if let count {
                    PolkaCountBeats(shown: count, place: .shelf)
                        .padding(.horizontal, PolkaSpace.xs)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .polkaFace(in: RoundedRectangle(cornerRadius: PolkaRadius.md))
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .transaction { $0.animation = nil }
    }
}

/// The same beats while the panels are away, in a white capsule in the middle of the sheet's foot (canvas BP-09, NE-11): a count's while
/// one goes, else the metronome's dots while it is on.
struct PolkaSheetBeats: View {
    @ObservedObject private var notes: CountInBeats
    @ObservedObject private var take: CountInBeats
    @ObservedObject private var dots = Metronome.shared.dots

    init(_ counting: PolkaCounting) {
        notes = counting.notes
        take = counting.take
    }

    var body: some View {
        Group {
            if let count = notes.shown ?? take.shown {
                plate(PolkaCountBeats(shown: count, place: .sheet))
            } else if let dots = dots.shown {
                plate(PolkaBeatDots(shown: dots, place: .sheet))
            }
        }
        .transaction { $0.animation = nil }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func plate(_ beats: some View) -> some View {
        beats
            .padding(.horizontal, PolkaCountMeasure.sheetSide)
            .frame(minHeight: PolkaSize.sheetCapsule)
            .polkaSurface(.capsule)
    }
}

/// The metronome's dots under its sign on the shelf, in its plate's own room (canvas NE-10); nothing while it is off.
struct PolkaDotsUnderSign: View {
    @ObservedObject var dots: MetronomeDots

    var body: some View {
        if let shown = dots.shown {
            PolkaBeatDots(shown: shown, place: .shelf)
                .transaction { $0.animation = nil }
                .accessibilityHidden(true)
        }
    }
}

/// «1 2 3 | 1 2 ♫»: every beat in a cell as wide as it is sounding, so none moves as the count goes; the one sounding larger and red, a line between the bars, a small dot between two beats longer than a second, and where the music comes in inside a
/// bar a note on its beat (canvas IN-24…IN-26). Where they do not all fit, the bar being counted, then its sounding beat alone.
struct PolkaCountBeats: View {
    let shown: CountInBeats.Shown
    let place: PolkaBeatsPlace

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
        return HStack(spacing: place.gap) {
            ForEach(bars, id: \.self) { bar in
                if bar != bars.first {
                    Rectangle().fill(PolkaColor.controlBorder)
                        .frame(width: PolkaCountMeasure.barLineWidth, height: PolkaCountMeasure.barLineHeight)
                }
                HStack(spacing: place.gap) {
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
        let number = String(shown.count.beats[index].number)
        return ZStack {
            written(number, size: place.beatSounding, weight: .bold).hidden()
            written(number, size: sounds ? place.beatSounding : place.beat, weight: sounds ? .bold : .semibold)
                .foregroundStyle(sounds ? PolkaColor.playhead : PolkaColor.textMuted)
        }
        .frame(minWidth: PolkaCountMeasure.least)
    }

    private func written(_ number: String, size: CGFloat, weight: Font.Weight) -> some View {
        Text(number).font(PolkaType.speedValue.sized(size).fixedFont.weight(weight)).monospacedDigit()
    }

    /// The beat the music comes in on: a note, not a number.
    private var entry: some View {
        PolkaIcon(.note, size: place.beat).foregroundStyle(PolkaColor.ink)
    }
}

/// The bar's beats as dots (canvas NE-10, NE-11, NE-13): the first larger, the one heard red and the largest until the next; in a bar
/// that does not click all hollow. Every dot in a cell as wide as the heard one, closer where they do not fit; then the beat heard stands alone.
struct PolkaBeatDots: View {
    let shown: MetronomeDots.Shown
    let place: PolkaBeatsPlace

    var body: some View {
        ViewThatFits(in: .horizontal) {
            row(0..<shown.beats, gap: (place.dotFirst + place.dotRest) / 2 + place.dotGap - place.dotNow)
            row(0..<shown.beats, gap: (place.dotRest - place.dotNow) / 2)
            row((shown.now ?? 0)..<(shown.now ?? 0) + 1, gap: 0)
        }
    }

    private func row(_ beats: Range<Int>, gap: CGFloat) -> some View {
        HStack(spacing: gap) {
            ForEach(beats, id: \.self) { dot($0).frame(width: place.dotNow, height: place.dotNow) }
        }
        .fixedSize()
    }

    private func dot(_ beat: Int) -> some View {
        let now = beat == shown.now
        let size = now ? place.dotNow : beat == 0 ? place.dotFirst : place.dotRest
        return Circle().fill(now ? PolkaColor.playhead : shown.silent ? Color.clear : PolkaColor.textMuted)
            .overlay {
                if shown.silent, !now { Circle().strokeBorder(PolkaColor.textMuted, lineWidth: PolkaCountMeasure.ring) }
            }
            .frame(width: size, height: size)
    }
}
