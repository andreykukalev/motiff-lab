import SwiftUI

/// Whether the panels round the notes are put away (kit rules, «Скрыть панели»; brief 4.2.16; canvas PS-13…PS-15): the top
/// bar, the piece's strip, the shelf and the open panel go with a touch of the empty paper and are back as they were with
/// the next one. The one owner of that; it is no mode and is never kept, so a piece always opens with its panels. What is
/// open and chosen stays its owners', unchanged: the frame only draws the panels or clean paper in their places
/// (PolkaPieceFrame). Made with the piece's tools (PolkaPieceTools), which say when a touch of the paper counts.
@MainActor
final class PolkaPanelsAway: ObservableObject {
    @Published private(set) var away = false

    /// Hides the panels, and the keyboard with a panel that was typed in.
    func hide() {
        guard !away else { return }
        Typing.shared.hide()
        away = true
    }

    func bringBack() {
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

/// The clean paper where a panel was: a touch of it brings the panels back.
struct PolkaCleanPaper: View {
    let touched: () -> Void

    var body: some View {
        Color.clear
            .contentShape(Rectangle())
            .onTapGesture(perform: touched)
            .accessibilityHidden(true)
    }
}

extension View {
    /// A panel put away: in its place and at its size, with all it holds, and neither seen, touched nor read.
    func polkaAway(_ away: Bool) -> some View {
        opacity(away ? 0 : 1).allowsHitTesting(!away).accessibilityHidden(away)
    }

    /// The same for what a panel's place holds beside something that stays while the panels are away (the strip, whose
    /// line a notice stands on): it follows the frame's word (`polkaPanelsAway`).
    func polkaAwayWithPanels() -> some View { modifier(PolkaAwayWithPanels()) }
}

private struct PolkaAwayWithPanels: ViewModifier {
    @Environment(\.polkaPanelsAway) private var away

    func body(content: Content) -> some View { content.polkaAway(away) }
}

private struct PolkaPanelsAwayKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// The panels are away, for the top bar, whose count before the music is still seen (PolkaPieceTopBar), the strip,
    /// whose line may hold a notice (PolkaPieceFoot), and the open panel, whose microphone stops (PolkaAssistantFoot).
    var polkaPanelsAway: Bool {
        get { self[PolkaPanelsAwayKey.self] }
        set { self[PolkaPanelsAwayKey.self] = newValue }
    }
}
