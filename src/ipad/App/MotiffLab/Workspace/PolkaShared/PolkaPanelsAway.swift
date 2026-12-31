import SwiftUI

/// Whether the panels round the notes are put away (kit rules, «Скрыть панели»; brief 4.2.16; canvas PS-13…PS-15): the top
/// bar, the piece's map, the shelf and the open panel go with a touch of the empty paper and are back as they were with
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
        if away { return bringBack() }
        if Typing.shared.pressedTyping { return Typing.shared.hide() }
        for closes in onTop where closes() { return }
        hide()
    }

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

/// Clean paper, where a panel was or behind two places side by side: what a finger's or the stylus's touch of it does
/// (SheetTouch); nothing is written there.
struct PolkaCleanPaper: UIViewRepresentable {
    let touched: () -> Void

    func makeCoordinator() -> SheetTouch { SheetTouch() }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.addGestureRecognizer(context.coordinator)
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        context.coordinator.touched = { [touched] _, held in if !held { touched() } }
    }
}

extension View {
    /// A panel put away: at its size, with all it holds, and neither seen, touched nor read. It fades in the panels' own time or, one that
    /// `slides`, is carried out of sight by the frame it stands in (PolkaPieceFrame).
    func polkaAway(_ away: Bool, slides: Bool = false) -> some View {
        modifier(PolkaPutAway(away: away, slides: slides))
    }
}

private struct PolkaPutAway: ViewModifier {
    let away: Bool
    let slides: Bool
    @Environment(\.accessibilityReduceMotion) private var still

    func body(content: Content) -> some View {
        content.animation(still ? nil : PolkaMotion.panelMove) { $0.opacity(away && !slides ? 0 : 1) }
            .allowsHitTesting(!away).accessibilityHidden(away)
            .transformEnvironment(\.polkaPutAway) { $0 = $0 || away }
    }
}

/// How the top bar is put away, for the count before the music, which stays where it always stands.
struct PolkaBarAway: Equatable {
    /// How far up the bar is carried.
    var lift: CGFloat = 0
    /// What is seen in its place lies on the notes' page.
    var onPage = false
}

private struct PolkaBarAwayKey: EnvironmentKey {
    static let defaultValue = PolkaBarAway()
}

extension View {
    /// Of the top bar, but still seen in its place while it is away (kit rules, «Скрыть панели»).
    func polkaStaysAsTheBarGoes() -> some View { modifier(PolkaStaysAsTheBarGoes()) }
}

private struct PolkaStaysAsTheBarGoes: ViewModifier {
    @Environment(\.polkaBarAway) private var bar

    func body(content: Content) -> some View { content.offset(y: bar.lift).polkaOnPage(bar.onPage) }
}

private struct PolkaPanelsAwayKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var polkaBarAway: PolkaBarAway {
        get { self[PolkaBarAwayKey.self] }
        set { self[PolkaBarAwayKey.self] = newValue }
    }

    /// The panels are away, for the top bar, whose count before the music is still seen (PolkaPieceTopBar), the strip's
    /// line, whose notice is the clean paper's then (PolkaPieceLine), and the open panel, whose microphone stops
    /// (PolkaAssistantFoot).
    var polkaPanelsAway: Bool {
        get { self[PolkaPanelsAwayKey.self] }
        set { self[PolkaPanelsAwayKey.self] = newValue }
    }
}
