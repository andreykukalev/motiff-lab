import SwiftUI
import UIKit

/// Why the whole-piece strip is open (kit rules, «Лист на пюпитре»; brief 6.8.4 item 13; Andrei's answer 6 of 21.12): at
/// rest it is thin; a touch opens it, and it closes by a touch beside it or the kit's time without a touch; opened by
/// the app (the piece opened; a jump from the strip that left the cursor out of sight) it stays until a choice, Play or
/// a touch beside it, never by time. It never opens by itself because the cursor left the screen (scrolling keeps it
/// thin), and never while a panel of the screen is open. The rule alone, pure (PolkaStripOpeningTests); the time is
/// PolkaStripModel's.
enum PolkaStripOpening: Equatable, Sendable {
    /// Opened by a touch: closes `strip-closes` after the last touch of it.
    case touched
    /// Opened or kept by the app: no time closes it.
    case held(Hold)

    enum Hold: Equatable, Sendable {
        /// The piece opened with what the strip offers at once («Продолжить с фразы N», the phrases' stage).
        case opening
        /// A jump from the strip left the cursor out of sight: open with «Вернуться к курсору» until it shows again.
        case away
    }

    enum Event: Equatable, Sendable {
        /// A touch of the strip itself.
        case touch
        /// The piece opened with something for the strip to offer.
        case pieceOpened
        /// The notes went where the strip was touched; `cursorAway`, the cursor is out of sight now.
        case jumped(cursorAway: Bool)
        /// The cursor left the screen or showed again.
        case cursor(away: Bool)
        /// The kit's time passed without a touch.
        case idle
        /// A touch beside the strip, Play pressed, a place or a phrase chosen, a panel opened.
        case outside, play, chose, panel
    }

    /// The strip after `event`: nil is thin.
    static func after(_ event: Event, from state: PolkaStripOpening?, panelOpen: Bool) -> PolkaStripOpening? {
        switch event {
        case .outside, .play, .chose, .panel:
            return nil
        case .idle:
            return state == .touched ? nil : state
        case .touch:
            return panelOpen ? nil : state ?? .touched
        case .pieceOpened:
            return panelOpen ? nil : .held(.opening)
        case .jumped(let away), .cursor(let away):
            if away, state == .touched { return .held(.away) }
            if !away, state == .held(.away) { return .touched }
            return state
        }
    }
}

/// The whole-piece strip of a piece screen, thin or open: the one owner of that, for the notes' strip and the
/// recording's. Its screen's session holds it and tells it what happened (`take`); it counts the kit's time after the
/// last touch, but not while VoiceOver runs, which reads at its own pace and closes the strip by its escape
/// (E-pupitr-strip-3, as the notices stay until closed then).
@MainActor
final class PolkaStripModel: ObservableObject {
    @Published private(set) var opening: PolkaStripOpening?
    /// A panel of the screen is open: the strip stays thin (kit rules, «Весь холст в виде «Лист на пюпитре»»).
    private var panelOpen = false
    private var closes: Task<Void, Never>?

    var isOpen: Bool { opening != nil }

    /// What happened to the strip or beside it: it opens, stays or closes by the rule, and the time to close it by
    /// itself starts anew. Changes `opening`.
    func take(_ event: PolkaStripOpening.Event) {
        let next = PolkaStripOpening.after(event, from: opening, panelOpen: panelOpen)
        if next != nil, opening == nil { PolkaSpeed.untilDrawn(PolkaSpeed.tap) }
        if next != opening { opening = next }
        closes?.cancel()
        closes = nil
        guard next == .touched, !UIAccessibility.isVoiceOverRunning else { return }
        closes = Task { [weak self] in
            try? await Task.sleep(for: .seconds(PolkaMeasure.stripCloses))
            guard !Task.isCancelled else { return }
            self?.take(.idle)
        }
    }

    /// A panel of the screen opened or closed: open, the strip is thin and stays so. Changes `opening`.
    func panel(open: Bool) {
        panelOpen = open
        if open { take(.panel) }
    }
}
