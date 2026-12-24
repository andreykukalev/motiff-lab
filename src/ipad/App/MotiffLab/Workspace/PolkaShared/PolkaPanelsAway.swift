import SwiftUI

/// Whether the panels round the notes are put away (kit rules, «Скрыть панели»; brief 4.2.16; canvas PS-13…PS-15): the top
/// bar, the piece's strip, the shelf and the open panel go with a touch of the empty paper and are back as they were with
/// the next one. The one owner of that; it is no mode and is never kept, so a piece always opens with its panels. What is
/// open and chosen stays its owners', unchanged: the frame only draws the panels or clean paper in their places
/// (PolkaPieceFrame). Made with the piece's tools (PolkaPieceTools), which say when a touch of the paper counts.
@MainActor
final class PolkaPanelsAway: ObservableObject {
    @Published private(set) var away = false
    /// What lies over the notes and is closed by a touch of the paper before any panel goes: each closes itself if it is
    /// open and says whether this touch closed it. The notes' screen names them (PolkaPanelsFollow); a menu and the speed's
    /// window close by a touch beside them of their own (PolkaPopoverLayer), which the paper is not told of.
    var onTop: [@MainActor () -> Bool] = []

    /// The empty paper touched (kit rules, «Скрыть панели»): the panels are back, or what lies on top closes first
    /// («Сначала закрывается верхнее»), the keyboard among it, or they go.
    func paperTouched() {
        TouchDiary.note("PAPER:\(away):\(Typing.shared.pressedTyping)")
        if away { return bringBack() }
        if Typing.shared.pressedTyping { return Typing.shared.hide() }
        for (index, closes) in onTop.enumerated() where closes() { TouchDiary.note("CLOSED:\(index)"); return }
        hide()
    }

    /// Hides the panels, and the keyboard with a panel that was typed in.
    func hide() {
        TouchDiary.note("HIDE:\(away)")
        guard !away else { return }
        Typing.shared.hide()
        away = true
    }

    func bringBack() {
        TouchDiary.note("BACK:\(away)")
        if away { away = false }
    }
}

/// Draws a screen by whether its panels are away, so the screen is built again when only that changes and its session is
/// not told.
struct PolkaPanelsReader<Content: View>: View {
    @ObservedObject var panels: PolkaPanelsAway
    @ViewBuilder let content: (_ away: Bool) -> Content

    var body: some View { content(panels.away) }
}

/// Clean paper, where a panel was or behind two places side by side: what a finger's touch of it does, the stylus's never
/// (PdfPaper).
struct PolkaCleanPaper: UIViewRepresentable {
    let touched: () -> Void

    func makeCoordinator() -> PdfPaper { PdfPaper() }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        TouchDiary.note("MADE")
        context.coordinator.attach(to: view)
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        context.coordinator.touched = touched
    }
}

extension View {
    /// A panel put away: in its place and at its size, with all it holds, and neither seen, touched nor read.
    func polkaAway(_ away: Bool) -> some View {
        opacity(away ? 0 : 1).allowsHitTesting(!away).accessibilityHidden(away)
    }
}

private struct PolkaPanelsAwayKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// The panels are away, for the top bar, whose count before the music is still seen (PolkaPieceTopBar), the strip's
    /// line, whose notice is the clean paper's then (PolkaPieceTellsOnLine), and the open panel, whose microphone stops
    /// (PolkaAssistantFoot).
    var polkaPanelsAway: Bool {
        get { self[PolkaPanelsAwayKey.self] }
        set { self[PolkaPanelsAwayKey.self] = newValue }
    }
}
