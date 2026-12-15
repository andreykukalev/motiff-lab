import SwiftUI

/// The progress of the score a panel sends, for its bar.
@MainActor
final class ScanFeed: ObservableObject {
    @Published var progress: ScanProgress?
}

/// A bar of segments, a page or a piece each (v0.5.6, #533 section 1): done filled, waiting empty, the current one marked
/// as going on (a slow pulse, still with Reduce Motion) and filled only by what is really done of it. Past `denseAbove`
/// segments they touch, so each stays wide enough to see.
struct ProgressSegments: View {
    struct Segment: Equatable {
        var state: ScanProgress.State
        /// For a current piece of a batch: the share of its pages read.
        var filled = 0.0
    }

    let segments: [Segment]
    var denseAbove = 40
    var height = CGFloat.ds("s-1")
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let dense = segments.count > denseAbove
        HStack(spacing: dense ? 0 : 2) {
            ForEach(segments.indices, id: \.self) { index in
                segment(segments[index], radius: dense ? 0 : height / 2)
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func segment(_ segment: Segment, radius: CGFloat) -> some View {
        if segment.state == .current {
            bar(segment, radius: radius)
                .phaseAnimator(reduceMotion ? [1.0] : [1.0, 0.45]) { content, phase in
                    content.opacity(phase)
                } animation: { _ in
                    Animation.ds("t-slow").speed(0.25)
                }
        } else {
            bar(segment, radius: radius)
        }
    }

    private func bar(_ segment: Segment, radius: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius)
        return shape
            .fill(Color.ds(segment.state == .done ? "ink-2" : segment.state == .current ? "hairline-strong" : "hairline"))
            .overlay(alignment: .leading) {
                if segment.state == .current, segment.filled > 0 {
                    GeometryReader { box in
                        Rectangle().fill(Color.ds("ink-2")).frame(width: box.size.width * min(1, segment.filled))
                    }
                }
            }
            .clipShape(shape)
            .frame(maxWidth: .infinity)
    }
}

/// While a score's notes are read: a segment a page, «Страница 3 из 8», and about how long is left once a page is timed.
struct ScanProgressBar: View {
    let progress: ScanProgress
    let text: UIText

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
            ProgressSegments(segments: progress.states.map { ProgressSegments.Segment(state: $0) })
            Text(progress.caption(text))
                .monospacedDigit()
                .dsType(.caption)
                .foregroundStyle(Color.ds("ink-2"))
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text["scan.progressLabel"])
        .accessibilityValue(progress.caption(text))
        .accessibilityAddTraits(.updatesFrequently)
    }
}
