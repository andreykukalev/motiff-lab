import SwiftUI

/// «Вид» in the top strip (v1.11, plan item 1; «Вид страницы» alone since v1.7 e-3, ADR 0036 section 3, spec
/// score-reading §4): the kit's `eye` (what shows; v1.11 words, as Navigate keeps `scroll`) and its word, the icon
/// alone where the bar is short, opens one menu under it: «Вид страницы» (how the pages turn, their size, concert mode)
/// and, on the notes, what shows over them: the recording notes' part (v1.8 з-6) and the list of extra information and
/// the player's layers, which ⓘ and its list held before (the lead's decision 3: the layers live here alone, More no
/// longer repeats them). The piano roll is the shelf's (the lead's decision 2). It holds no controller: the screen
/// hands it the menu and the layers made.
struct ViewButton<Layers: View>: View {
    let menu: PageViewMenu
    let text: UIText
    var compact = false
    /// What shows over the notes (the recording notes' part and `LayersList`); nil on the PDF, a picture with no layers.
    let layers: Layers?
    /// Whether the menu is open: the button's own, as the mode's and «Инструмент»'s, so a bar laid out again (the iPad
    /// turned, the row gone compact) closes it rather than moving it (E-bar-8); concert mode takes the bar and the menu.
    @State private var open = false

    var body: some View {
        Button {
            open.toggle()
        } label: {
            HStack(spacing: CGFloat.ds("s-1")) {
                Icon(name: "eye", size: CGFloat.ds("icon-l"))
                if !compact { Text(text["bar.view"]).dsType(.label).lineLimit(1).fixedSize() }
            }
            .padding(.horizontal, compact ? 0 : CGFloat.ds("s-2"))
            .frame(minWidth: CGFloat.ds("h-control"), minHeight: CGFloat.ds("h-control"))
        }
        .buttonStyle(BarActionStyle(on: open))
        .accessibilityLabel(text["bar.view"])
        .accessibilityHint(text[layers == nil ? "pageView.title" : "bar.viewHint"])
        .accessibilityIdentifier("ml-bar-view")
        .stripPopover(isPresented: $open) {
            BarMenuScroll {
                VStack(alignment: .leading, spacing: CGFloat.ds("s-3")) {
                    Text(text["pageView.title"]).overline()
                    menu
                    if let layers {
                        Rectangle().fill(Color.ds("hairline")).frame(height: 1)
                        layers
                    }
                }
                .padding(CGFloat.ds("s-4"))
            }
        }
    }
}

extension ViewButton where Layers == EmptyView {
    /// «Вид» on the PDF: «Вид страницы» alone.
    init(menu: PageViewMenu, text: UIText, compact: Bool = false) {
        self.init(menu: menu, text: text, compact: compact, layers: nil)
    }
}

/// «Ноты крупнее» as the menu shows it: the piece's step (`LargerNotesAnswer`) and a step more (1) or less (-1)
/// (`ScoreController.chooseLargerNotes`).
struct LargerNotesChoice {
    let answer: LargerNotesAnswer
    /// Whether the pages shown are laid out for the screen (`LargerNotesModel.shown`), as the page is told.
    let laidForScreen: Bool
    let choose: (Int) -> Void
}

/// The menu: «По страницам» | «Лентой»; with pages, the sizes the screen's shape offers, «Половина страницы заранее» where
/// one page shows whole and «Вернуть размер» after a pinch; «Ноты крупнее» on the piece's own notes; «Концертный режим».
/// Only what works is shown.
struct PageViewMenu: View {
    @ObservedObject var model: PageViewModel
    /// The screen's shape: «Две рядом» only in landscape.
    let landscape: Bool
    let text: UIText
    /// Whether the page is zoomed in by a pinch now, read as the menu shows (`ScoreController.zoomed`).
    let zoomed: () -> Bool
    /// «Ноты крупнее» (spec score-reading §4.3, v1.7 e-6); nil where the notes have no step of their own (notes shown over
    /// the piece) and on the PDF, which is never laid out again.
    var larger: LargerNotesChoice? = nil
    /// Back to the chosen size (`ScoreController.restoreSize`).
    let restore: () -> Void
    /// The popover the menu is in, which goes as concert mode comes on.
    @Environment(\.dismiss) private var dismiss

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
                // Pages laid out for the screen show whole at any size: the choice is dimmed, kept for 100 % (E-score-19).
                .disabled(laidForScreen)
                .accessibilityHint(laidForScreen ? text["pageView.sizeLarger"] : "")
                // Only where one page shows whole (spec §4.1); two side by side turn one page at a time instead.
                if model.settings.size(landscape: landscape) == .page || laidForScreen {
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
            if let larger { largerNotes(larger) }
            concert
        }
    }

    /// Last, «Концертный режим» (spec score-reading §5, v1.7 e-7): the popover goes and the screen shows only the pages, until
    /// the corner is held; the line under it says how to leave.
    private var concert: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            Button(text["pageView.concert"]) {
                dismiss()
                model.choose(concert: true)
            }
            .buttonStyle(DSButtonStyle())
            Text(text["pageView.concertHint"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Whether the pages shown are laid out for the screen, as the page is told (`ScorePaging.sendPageViewNow`).
    private var laidForScreen: Bool { larger?.laidForScreen ?? false }

    /// «Ноты крупнее» − 100 % +, a step of 10 % each from the A4 layout (spec §4.3), the app's stepper, and what it does.
    private func largerNotes(_ larger: LargerNotesChoice) -> some View {
        let answer = larger.answer
        return VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            PageStepper(
                label: text["pageView.larger"], spoken: text["pageView.larger"], value: answer.step, range: 0...answer.maxStep,
                shown: text.format("pageView.largerPercent", String(answer.percent))
            ) { larger.choose($0) }
            Text(text["pageView.largerHint"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func caption(_ key: String) -> some View {
        Text(text[key]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
    }
}
