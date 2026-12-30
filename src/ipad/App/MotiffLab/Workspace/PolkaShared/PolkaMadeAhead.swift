import SwiftUI

/// Views that iPadOS takes long to make the first time in a run of the app, made ahead of the touch that shows them
/// (docs/performance.md, a popover with its content within 150 ms; #1262): once a run (`once`), when `ready` answers yes,
/// the content is laid out and drawn as it is, then taken away. A screen lays it behind its opaque paper, so it is never
/// seen; VoiceOver and touches do not reach it. It changes nothing of what the content shows.
struct PolkaMadeAhead<Content: View>: View {
    let once: PolkaOnceARun
    let ready: () async -> Bool
    @ViewBuilder let content: () -> Content
    @State private var making = false

    var body: some View {
        Color.clear
            .overlay {
                if making {
                    content()
                        .fixedSize()
                        .allowsHitTesting(false)
                        // Drawn by the next turn of the main queue, as `PolkaSpeed.untilDrawn` counts it.
                        .onAppear { DispatchQueue.main.async { making = false } }
                }
            }
            .accessibilityHidden(true)
            .task {
                guard await ready(), !Task.isCancelled, once.take() else { return }
                making = true
            }
    }
}

/// Something done once in a run of the app: the first to ask does it.
@MainActor
final class PolkaOnceARun {
    /// The notes' tempo window (PolkaPieceTempoWindow) made ahead.
    static let speedPopover = PolkaOnceARun()
    private var taken = false

    /// Whether it is still to be done; from then on it is not.
    func take() -> Bool {
        defer { taken = true }
        return !taken
    }
}
