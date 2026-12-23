import SwiftUI

/// What stage 3 puts on the right of the notes' shelf (brief 6.8.4 item 13 and 7.1 rule 18; kit rules, «Лист на
/// пюпитре»; canvas B-06, B-09, B-44, O-04): while the notes of the place are hidden, «Подсказки» and «Показать
/// ноты», and while they are open after a try, «Спрятать снова» (PolkaHiddenShelf); then the metronome's chip, only
/// while the metronome is on, which opens its panel; then «Инструменты» and «Спросить» (B-24, B-04), quiet icons that are
/// always there and are selected while their panels are open: this shelf is only of a piece with notes (B-118). None is the centre's: the centre's set is the same in every state. It alone
/// observes the hiding and the metronome, so the shelf is not drawn again when a hint is taken or the metronome changes.
struct PolkaPieceShelfTools: View {
    /// What stands there after the hidden notes' buttons, from the left.
    enum Item: Hashable {
        case metronome
        case tools
        case ask
    }

    /// The metronome's chip only while it is on (off, the metronome lives in the place's panel and in «Инструменты»).
    nonisolated static func items(metronomeOn: Bool) -> [Item] {
        metronomeOn ? [.metronome, .tools, .ask] : [.tools, .ask]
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
            case .tools: quietButton(.tools, text["polkaPiece.tools"], opens: .tools).accessibilityIdentifier("ml-tools")
            case .ask: quietButton(.ask, text["polkaPiece.ask"], opens: .assistant).accessibilityIdentifier("ml-ask")
            }
        }
    }

    private var metronomeChip: some View {
        PolkaShelfIconButton(icon: .metro, title: text["polkaPiece.metronome.chip"], hint: text["polkaPiece.metronome.open"],
                             selected: true, size: CGSize(width: PolkaSize.touchMin, height: PolkaSize.touchMin),
                             iconSize: PolkaMeasure.iconLarge) { show(.metronome) }
            .accessibilityIdentifier("ml-metronome-chip")
    }

    /// «Инструменты», «Спросить»: quiet (`text-muted`, the kit's 24) until its panel is open, then selected as any shelf
    /// icon; pressed again, the panel closes.
    private func quietButton(_ icon: PolkaIconName, _ title: String, opens wanted: PolkaPieceScreen.Panel) -> some View {
        let open = panel == wanted
        return Button {
            if open { panel = nil } else { show(wanted) }
        } label: {
            PolkaIcon(icon, size: PolkaMeasure.iconShelfQuiet)
                .foregroundStyle(open ? PolkaColor.ink : PolkaColor.textMuted)
        }
        .buttonStyle(PolkaShelfIconStyle(selected: open))
        .help(title)
        .accessibilityLabel(title)
        .polkaSelected(open)
    }

    private func show(_ wanted: PolkaPieceScreen.Panel) {
        guard panel != wanted else { return }
        PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
        panel = wanted
    }
}
