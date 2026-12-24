import SwiftUI

/// The page of notes is white in both themes, and what lies on it takes the light theme's values (kit rules, «Белая
/// страница и тёплая бумага», 24.12): only what is round it, the bars, the shelf and the panels, follows the theme. The
/// score's page keeps to that in itself (score.css); here is the same for what SwiftUI lays over it.
extension View {
    /// Lies on the page (`lies`: now), so it is drawn in the light theme.
    func polkaOnPage(_ lies: Bool = true) -> some View { modifier(PolkaOnPage(lies: lies)) }

    /// Notes in a panel, a list or an answer stand on a white card, whose edge goes `xs` past them and moves nothing. On
    /// the light theme's paper there is no card to see, so none is drawn.
    func polkaNotesCard(_ drawn: Bool = true) -> some View { modifier(PolkaNotesCard(drawn: drawn)) }
}

private struct PolkaOnPage: ViewModifier {
    let lies: Bool
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View { content.environment(\.colorScheme, lies ? .light : scheme) }
}

private struct PolkaNotesCard: ViewModifier {
    let drawn: Bool
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content.background {
            if drawn, scheme == .dark {
                RoundedRectangle(cornerRadius: PolkaRadius.sm).fill(PolkaColor.page).padding(-PolkaSpace.xs)
            }
        }
    }
}
