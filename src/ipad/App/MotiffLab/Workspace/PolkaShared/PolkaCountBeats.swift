import SwiftUI

/// The counts whose beats show at the top of a piece's screen: the notes' and a take's (brief 4.4.16).
@MainActor
struct PolkaCounting {
    let notes: CountInBeats
    let take: CountInBeats
}

/// The beats of a count in the title's place (canvas PS-06; kit rules, «Семь правок»: «Доли вверху на месте названия»),
/// on the bar's `paper` over whatever stands there, only while one goes: nothing moves, and the title is back as the
/// music starts. Not VoiceOver's, for the beats sound (brief 4.4.16); with no animation at all.
struct PolkaCountCover: View {
    @ObservedObject var notes: CountInBeats
    @ObservedObject var take: CountInBeats

    var body: some View {
        if let shown = notes.shown ?? take.shown {
            PolkaCountBeats(shown: shown)
                .frame(maxWidth: .infinity)
                .frame(height: PolkaSize.topbar)
                .background(PolkaColor.paper)
                .transaction { $0.animation = nil }
                .accessibilityHidden(true)
                .preference(key: PolkaCountShows.self, value: true)
        }
    }
}

/// A count's beats show at the top of the screen, for the frame round the notes, which keeps their place free (PolkaPieceFrame).
struct PolkaCountShows: PreferenceKey {
    static let defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

/// «1 2 3 | 1 2»: every beat in a cell of its own, so none moves as the count goes; the one sounding large on a brass
/// plate, a line between the bars. Where they do not all fit, the bar being counted, then its sounding beat alone.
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
        HStack(spacing: PolkaSpace.sm) {
            ForEach(bars, id: \.self) { bar in
                if bar != bars.first {
                    Rectangle().fill(PolkaColor.controlBorder)
                        .frame(width: PolkaMeasure.countBarLineWidth, height: PolkaMeasure.countBeat)
                }
                HStack(spacing: PolkaSpace.xs) { ForEach(bar, id: \.self, content: beat) }
            }
        }
        .fixedSize()
    }

    private func beat(_ index: Int) -> some View {
        let sounds = index == shown.sounding
        let face = PolkaType.speedValue.sized(sounds ? PolkaMeasure.countBeatSounding : PolkaMeasure.countBeat)
        return Text(String(shown.count.beats[index].number))
            .font(face.fixedFont).monospacedDigit()
            .foregroundStyle(sounds ? PolkaColor.onBrass : PolkaColor.textMuted)
            .frame(width: PolkaSize.control, height: PolkaSize.control)
            .background(sounds ? PolkaColor.brass : Color.clear, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
    }
}
