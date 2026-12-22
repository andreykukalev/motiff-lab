import SwiftUI

/// What stage 3 puts on the right of the notes' shelf (brief 6.8.4 item 13 and 7.1 rule 18; kit rules, «Лист на
/// пюпитре»; canvas B-06, B-09, O-04): while the notes of the place are hidden, «Подсказки» and «Показать ноты», and
/// while they are open after a try, «Спрятать снова» (PolkaHiddenShelf); then «Инструменты», a quiet icon that is
/// always there and is selected while its panel is open. None is the centre's: the centre's set is the same in every
/// state. It alone observes the hiding, so the shelf is not drawn again when a hint is taken.
struct PolkaPieceShelfTools: View {
    @ObservedObject var hiding: PolkaHiddenNotes
    let text: UIText
    /// The screen's open panel.
    @Binding var panel: PolkaPieceScreen.Panel?

    var body: some View {
        PolkaHiddenShelf(hiding: hiding, text: text)
        toolsButton
    }

    /// «Инструменты»: quiet (`text-muted`, the kit's 24) until its panel is open, then selected as any shelf icon.
    private var toolsButton: some View {
        let open = panel == .tools
        return Button {
            if open { panel = nil } else { show(.tools) }
        } label: {
            PolkaIcon(.tools, size: PolkaMeasure.iconShelfQuiet)
                .foregroundStyle(open ? PolkaColor.ink : PolkaColor.textMuted)
        }
        .buttonStyle(PolkaShelfIconStyle(selected: open))
        .help(text["polkaPiece.tools"])
        .accessibilityLabel(text["polkaPiece.tools"])
        .polkaSelected(open)
        .accessibilityIdentifier("ml-tools")
    }

    private func show(_ wanted: PolkaPieceScreen.Panel) {
        guard panel != wanted else { return }
        PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
        panel = wanted
    }
}
