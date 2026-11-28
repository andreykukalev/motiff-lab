import SwiftUI

/// «Вид страницы» in the top strip (ADR 0036 section 3, spec score-reading §4, v1.7 e-3): the kit's `scroll` (a page with
/// arrows) opens the menu under it. It shows what `PageViewModel` holds and calls its choices, and holds no controller:
/// the screen hands it whether the page is zoomed in and how to restore the size.
struct PageViewButton: View {
    let menu: PageViewMenu
    let text: UIText
    /// Whether the menu is open, kept by the bar, as its other popovers are.
    @Binding var open: Bool

    var body: some View {
        Button {
            open.toggle()
        } label: {
            Icon(name: "scroll", size: CGFloat.ds("icon-l")).frame(width: 40, height: 40)
        }
        .buttonStyle(BarActionStyle(on: open))
        .accessibilityLabel(text["pageView.title"])
        .popover(isPresented: $open) {
            menu
                .padding(CGFloat.ds("s-4"))
                .frame(width: ScoreScreen.popoverWidth, alignment: .leading)
                .presentationCompactAdaptation(.popover)
        }
    }
}

/// The menu: «По страницам» | «Лентой»; with pages, the sizes the screen's shape offers, «Половина страницы заранее» at
/// «Страница» and «Вернуть размер» after a pinch. Only what works is shown.
struct PageViewMenu: View {
    @ObservedObject var model: PageViewModel
    /// The screen's shape: «Две рядом» only in landscape.
    let landscape: Bool
    let text: UIText
    /// Whether the page is zoomed in by a pinch now, read as the menu shows (`ScoreController.zoomed`).
    let zoomed: () -> Bool
    /// Back to the chosen size (`ScoreController.restoreSize`).
    let restore: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-3")) {
            caption("pageView.turning")
            SegmentedChoice(
                options: PageViewSettings.Turning.allCases.map { ($0, text["pageView.\($0.rawValue)"]) },
                chosen: model.settings.turning, label: text["pageView.turning"]
            ) { model.choose($0) }
            if model.settings.turning == .pages {
                caption("pageView.size")
                SegmentedChoice(
                    options: PageViewSettings.sizes(landscape: landscape).map { ($0, text["pageView.size.\($0.rawValue)"]) },
                    chosen: model.settings.size(landscape: landscape), label: text["pageView.size"]
                ) { model.choose($0, landscape: landscape) }
                // Only where one page shows whole (spec §4.1); two side by side turn one page at a time instead.
                if model.settings.size(landscape: landscape) == .page {
                    Toggle(text["pageView.ahead"], isOn: Binding(get: { model.settings.ahead }, set: { model.choose(ahead: $0) }))
                        .dsType(.label)
                        .foregroundStyle(Color.ds("ink"))
                        .tint(Color.ds("accent"))
                        .accessibilityHint(text["pageView.aheadHint"])
                }
                Button(text["pageView.restore"], action: restore)
                    .buttonStyle(DSButtonStyle(kind: .quiet))
                    .disabled(!zoomed())
                    .accessibilityHint(text["pageView.restoreHint"])
            }
            // Here, as their items come: «Ноты крупнее» (e-6) and, last, «Концертный режим» (e-7).
        }
    }

    private func caption(_ key: String) -> some View {
        Text(text[key]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
    }
}
