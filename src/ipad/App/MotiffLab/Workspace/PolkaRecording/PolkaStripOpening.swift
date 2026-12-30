import SwiftUI
import UIKit

/// Whether a recording's whole strip stays open (kit rules, «Лист на пюпитре»; brief 6.8.4 item 13): at rest it is thin; a
/// touch opens it, and it closes by a touch beside it, the kit's time without a touch, Play or a panel; never open while a panel
/// of the screen is. The rule alone, pure (PolkaStripOpeningTests); the time is PolkaStripModel's.
enum PolkaStripOpening {
    enum Event: Equatable, Sendable {
        /// A touch of the strip itself.
        case touch
        /// The kit's time passed without a touch.
        case idle
        /// A touch beside the strip; VoiceOver's close of it; Play pressed, a panel opened.
        case outside, dismissed, play, panel
    }

    /// Whether the strip is open after `event`.
    static func after(_ event: Event, panelOpen: Bool) -> Bool {
        event == .touch && !panelOpen
    }
}

/// The recording's whole strip, thin or open: the one owner of that. Its screen's session holds it and tells it what happened
/// (`take`); it counts the kit's time after the
/// last touch, but not while VoiceOver runs, which reads at its own pace and closes the strip by its escape
/// (E-pupitr-strip-3, as the notices stay until closed then).
@MainActor
final class PolkaStripModel: ObservableObject {
    @Published private(set) var isOpen = false
    /// A panel of the screen is open: the strip stays thin (kit rules, «Весь холст в виде «Лист на пюпитре»»).
    private var panelOpen = false
    private var closes: Task<Void, Never>?

    /// What happened to the strip or beside it: it opens, stays or closes by the rule, and the time to close it by
    /// itself starts anew. Changes `isOpen`.
    func take(_ event: PolkaStripOpening.Event) {
        let next = PolkaStripOpening.after(event, panelOpen: panelOpen)
        if next, !isOpen { PolkaSpeed.untilDrawn(PolkaSpeed.tap) }
        if next != isOpen { isOpen = next }
        closes?.cancel()
        closes = nil
        guard next, !UIAccessibility.isVoiceOverRunning else { return }
        closes = Task { [weak self] in
            try? await Task.sleep(for: .seconds(PolkaMeasure.stripCloses))
            guard !Task.isCancelled else { return }
            self?.take(.idle)
        }
    }

    /// A touch began anywhere in the window, on the strip or `beside` it: an open one closes by the second or has its time
    /// anew. Changes `isOpen`.
    func touchBegan(beside: Bool) {
        if isOpen { take(beside ? .outside : .touch) }
    }

    /// A panel of the screen opened or closed: open, the strip is thin and stays so. Changes `isOpen`.
    func panel(open: Bool) {
        panelOpen = open
        if open { take(.panel) }
    }
}
