import SwiftUI
import UIKit

/// Why the whole-piece strip is open (kit rules, «Лист на пюпитре»; brief 6.8.4 item 13; Andrei's answers 6 of 21.12 and
/// 5 and 6 of 23.12): at rest it is thin; a touch opens it, and it closes by a touch beside it or the kit's time without
/// a touch; opened by the app (a jump from the strip that left the cursor out of sight, a label's walk, «Повтор» with no
/// place) it stays until a choice, Play or a touch beside it, never by time; as the piece opened, until a choice or Play
/// alone, whatever is scrolled or touched meanwhile. VoiceOver's close ends any of them. It never opens by itself because
/// the cursor left the screen (scrolling keeps it thin), and never while a panel of the screen is open. The rule alone,
/// pure (PolkaStripOpeningTests); the time is PolkaStripModel's.
enum PolkaStripOpening: Equatable, Sendable {
    /// Opened by a touch: closes `strip-closes` after the last touch of it.
    case touched
    /// Opened or kept by the app: no time closes it.
    case held(Hold)

    enum Hold: Equatable, Sendable {
        /// The piece opened as the musician left it, with «С начала пьесы».
        case opening
        /// The screen came to a place of a label's walk, with the walk's ways on.
        case walk
        /// «Повтор» touched with no place: «Место не выбрано», with what the strip offers to choose.
        case noPlace
        /// A jump from the strip left the cursor out of sight: open with «Вернуться к курсору» until it shows again.
        case away
    }

    enum Event: Equatable, Sendable {
        /// A touch of the strip itself.
        case touch
        /// The piece opened as the musician left it.
        case pieceOpened
        /// The screen came to a place of a label's walk.
        case walked
        /// «Повтор» was touched with no place chosen.
        case noPlace
        /// The notes went where the strip was touched; `cursorAway`, the cursor is out of sight now.
        case jumped(cursorAway: Bool)
        /// The cursor left the screen or showed again.
        case cursor(away: Bool)
        /// The kit's time passed without a touch.
        case idle
        /// A touch beside the strip; VoiceOver's close of it; Play pressed, a place or a phrase chosen, a panel opened.
        case outside, dismissed, play, chose, panel
    }

    /// The strip after `event`: nil is thin.
    static func after(_ event: Event, from state: PolkaStripOpening?, panelOpen: Bool) -> PolkaStripOpening? {
        switch event {
        case .outside:
            return state == .held(.opening) ? state : nil
        case .dismissed, .play, .chose, .panel:
            return nil
        case .idle:
            return state == .touched ? nil : state
        case .touch:
            return panelOpen ? nil : state ?? .touched
        case .pieceOpened:
            return panelOpen ? nil : .held(.opening)
        case .walked:
            return panelOpen ? nil : .held(.walk)
        case .noPlace:
            return panelOpen ? nil : .held(.noPlace)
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
    /// The piece opened as it was left and nothing was chosen or played since, but a panel has the strip thin: it opens
    /// again as the panel closes.
    private var opensAgain = false
    private var closes: Task<Void, Never>?
    /// Whether the last touch, beside the strip, closed it.
    private var closedByTouch = false

    var isOpen: Bool { opening != nil }

    /// What happened to the strip or beside it: it opens, stays or closes by the rule, and the time to close it by
    /// itself starts anew. Changes `opening`.
    func take(_ event: PolkaStripOpening.Event) {
        switch event {
        case .panel: opensAgain = opensAgain || opening == .held(.opening)
        case .pieceOpened: opensAgain = panelOpen
        case .play, .chose, .dismissed: opensAgain = false
        default: break
        }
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

    /// A touch began anywhere in the window, on the strip or `beside` it: an open one closes by the second or has its time
    /// anew. Changes `opening` and what `takeClosing` tells.
    func touchBegan(beside: Bool) {
        let was = isOpen
        if was { take(beside ? .outside : .touch) }
        closedByTouch = was && !isOpen
    }

    /// Whether the touch that has just lifted closed the strip, told once: on the empty paper it does no more
    /// (PolkaPanelsAway.paperTouched).
    func takeClosing() -> Bool {
        defer { closedByTouch = false }
        return closedByTouch
    }

    /// The strip is off the screen (a PDF or a recording over the notes, the fingers' row in its place) and hears no touch:
    /// one that closed it as it went is no touch of the paper that comes. Changes what `takeClosing` tells.
    func leftScreen() {
        closedByTouch = false
    }

    /// A panel of the screen opened or closed: open, the strip is thin and stays so; closed, the strip the piece opened
    /// with is open again (`opensAgain`). Changes `opening`.
    func panel(open: Bool) {
        panelOpen = open
        if open { take(.panel) } else if opensAgain { take(.pieceOpened) }
    }
}
