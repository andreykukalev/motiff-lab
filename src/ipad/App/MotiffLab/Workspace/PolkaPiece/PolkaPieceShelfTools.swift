import SwiftUI

/// What stage 3 puts on the right of the notes' shelf (brief 6.8.4 item 13 and 7.1 rule 18; kit rules, «Лист на
/// пюпитре»; canvas B-06, B-09, B-44, O-04): while the notes of the place are hidden, «Подсказки» and «Показать
/// ноты», and while they are open after a try, «Спрятать снова» (PolkaHiddenShelf); then the metronome's chip, only
/// while the metronome is on, which opens its panel; then «Инструменты», a quiet icon that is always there and is
/// selected while its panel is open. None is the centre's: the centre's set is the same in every state. It alone
/// observes the hiding and the metronome, so the shelf is not drawn again when a hint is taken or the metronome changes.
struct PolkaPieceShelfTools: View {
    /// What stands there after the hidden notes' buttons, from the left.
    enum Item: Hashable {
        case metronome
        case tools
    }

    /// The metronome's chip only while it is on (off, the metronome lives in the place's panel and in «Инструменты»).
    nonisolated static func items(metronomeOn: Bool) -> [Item] {
        metronomeOn ? [.metronome, .tools] : [.tools]
    }

    @ObservedObject var hiding: PolkaHiddenNotes
    let text: UIText
    /// The screen's open panel.
    @Binding var panel: PolkaPieceScreen.Panel?
    @ObservedObject private var metronome = Metronome.shared

    var body: some View {
        PolkaHiddenShelf(hiding: hiding, text: text)
        ForEach(Self.items(metronomeOn: metronome.running), id: \.self) { item in
            switch item {
            case .metronome: metronomeChip
            case .tools: toolsButton
            }
        }
    }

    private var metronomeChip: some View {
        PolkaShelfIconButton(icon: .metro, title: text["polkaPiece.metronome.chip"], hint: text["polkaPiece.metronome.open"],
                             selected: true, size: CGSize(width: PolkaSize.touchMin, height: PolkaSize.touchMin),
                             iconSize: PolkaMeasure.iconLarge) { show(.metronome) }
            .accessibilityIdentifier("ml-metronome-chip")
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
