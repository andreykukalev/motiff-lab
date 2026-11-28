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

/// «Ноты крупнее» as the menu shows it: the piece's step (`LargerNotesAnswer`) and a step more (1) or less (-1)
/// (`ScoreController.chooseLargerNotes`).
struct LargerNotesChoice {
    let answer: LargerNotesAnswer
    let choose: (Int) -> Void
}

/// The menu: «По страницам» | «Лентой»; with pages, the sizes the screen's shape offers and «Вернуть размер» after a
/// pinch; «Ноты крупнее» on the piece's own notes. Only what works is shown.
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
                Button(text["pageView.restore"], action: restore)
                    .buttonStyle(DSButtonStyle(kind: .quiet))
                    .disabled(!zoomed())
                    .accessibilityHint(text["pageView.restoreHint"])
            }
            if let larger { largerNotes(larger) }
            // Here, as their items come: «Половина страницы заранее» (e-5) and, last, «Концертный режим» (e-7).
        }
    }

    /// Whether the piece's notes are laid out for the screen, above 100 %.
    private var laidForScreen: Bool { (larger?.answer.step ?? 0) > 0 }

    /// «Ноты крупнее» − 100 % +, a step of 10 % each from the A4 layout (spec §4.3), as the app's other steppers
    /// (`PageStepper`, which shows only a number), and what it does; VoiceOver adjusts it as one control.
    private func largerNotes(_ larger: LargerNotesChoice) -> some View {
        let answer = larger.answer
        let percent = text.format("pageView.largerPercent", String(answer.percent))
        return VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            HStack(spacing: CGFloat.ds("s-2")) {
                Text(text["pageView.larger"]).dsType(.body).foregroundStyle(Color.ds("ink"))
                Spacer(minLength: CGFloat.ds("s-2"))
                largerStep("−", by: -1, off: answer.step <= 0, larger)
                Text(percent).dsType(.bodyStrong).monospacedDigit().foregroundStyle(Color.ds("ink"))
                largerStep("+", by: 1, off: answer.step >= answer.maxStep, larger)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(text["pageView.larger"])
            .accessibilityValue(percent)
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: larger.choose(1)
                case .decrement: larger.choose(-1)
                @unknown default: break
                }
            }
            Text(text["pageView.largerHint"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// − or +: a step `by`, a fingertip's target, dimmed at either end; not repeated while held, as each step lays the
    /// notes out again.
    private func largerStep(_ sign: String, by change: Int, off: Bool, _ larger: LargerNotesChoice) -> some View {
        Button { larger.choose(change) } label: {
            Text(sign).dsType(.heading).frame(width: CGFloat.ds("h-touch"), height: CGFloat.ds("h-touch"))
        }
        .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
        .disabled(off)
    }

    private func caption(_ key: String) -> some View {
        Text(text[key]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
    }
}
