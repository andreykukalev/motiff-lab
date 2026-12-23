import SwiftUI

/// The two slots of what is on, left of the arrows on the notes' shelf (kit rules, «Семь правок», 23.12; brief 6.8.4
/// item 13; canvas C-04, B-44): further from the arrow «+1 перед местом» while it sounds a bar, nearest the metronome
/// while it runs. Each has its place whatever the other does, and off it leaves it empty, so nothing beside them ever
/// moves. A touch opens where it is turned off: the place's panel, the metronome's. It alone observes the metronome, so
/// the shelf is not drawn again when the metronome changes.
struct PolkaPieceShelfSlots: View {
    enum Item: Hashable {
        case leadBar
        case metronome
    }

    /// What stands in each slot, from the left; nil for an empty one.
    nonisolated static func items(leadBar: Bool, metronome: Bool) -> [Item?] {
        [leadBar ? .leadBar : nil, metronome ? .metronome : nil]
    }

    let leadBar: Bool
    let text: UIText
    let openPlace: () -> Void
    let openMetronome: () -> Void
    @ObservedObject private var metronome = Metronome.shared

    init(leadBar: Bool, text: UIText, openPlace: @escaping () -> Void, openMetronome: @escaping () -> Void) {
        self.leadBar = leadBar
        self.text = text
        self.openPlace = openPlace
        self.openMetronome = openMetronome
    }

    var body: some View {
        HStack(spacing: PolkaSpace.sm) {
            ForEach(Array(Self.items(leadBar: leadBar, metronome: metronome.running).enumerated()), id: \.offset) { _, item in
                ZStack {
                    switch item {
                    case .leadBar?:
                        button(.ctx, text["polkaPiece.leadBar.chip"], hint: text["polkaPiece.place.open"],
                               pointerHint: text["polkaPiece.leadBar"], action: openPlace)
                            .accessibilityIdentifier("ml-lead-bar-chip")
                    case .metronome?:
                        button(.metro, text["polkaPiece.metronome.chip"], hint: text["polkaPiece.metronome.open"], action: openMetronome)
                            .accessibilityIdentifier("ml-metronome-chip")
                    case nil:
                        Color.clear
                    }
                }
                .frame(width: PolkaSize.reach, height: PolkaSize.reach)
            }
        }
    }

    private func button(_ icon: PolkaIconName, _ title: String, hint: String, pointerHint: String? = nil,
                        action: @escaping () -> Void) -> some View {
        PolkaShelfIconButton(icon: icon, title: title, hint: hint, selected: true, pointerHint: pointerHint) {
            PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
            action()
        }
    }
}

/// The right of the notes' shelf (brief 6.8.4 item 13 and 7.1 rule 18; kit rules, «Лист на пюпитре»; canvas PS-01,
/// B-06, B-24): «Инструменты» and «Спросить», quiet icons selected while their panels are open; this shelf is only of
/// a piece with notes (B-118). While the place's notes are hidden the one way out, «Показать ноты», stands in their
/// place and is as wide as the two (B-09, O-04), so the set never moves.
struct PolkaPieceShelfTools: View {
    @ObservedObject var hiding: PolkaHiddenNotes
    let text: UIText
    /// The screen's open panel.
    @Binding var panel: PolkaPieceScreen.Panel?

    var body: some View {
        if hiding.hidden {
            showButton
        } else {
            quietButton(.tools, text["polkaPiece.tools"], opens: .tools).accessibilityIdentifier("ml-tools")
            quietButton(.ask, text["polkaPiece.ask"], opens: .assistant).accessibilityIdentifier("ml-ask")
        }
    }

    /// «Показать ноты»; for an own phrase VoiceOver hears whose («Показать ноты фразы 3», O-04).
    private var showButton: some View {
        let own = hiding.ownName
        let spoken = own.map { text.format("polkaPiece.hidden.show.phrase", $0) } ?? text["polkaPiece.hidden.show"]
        return Button(text["polkaPiece.hidden.show"], action: hiding.show)
            .buttonStyle(PolkaBrassButtonStyle(width: 2 * PolkaSize.reach))
            .accessibilityLabel(spoken)
            .accessibilityIdentifier("ml-hidden-show")
    }

    /// «Инструменты», «Спросить»: quiet (`text-muted`, the kit's 24) until its panel is open, then selected as any shelf
    /// icon; pressed again, the panel closes.
    private func quietButton(_ icon: PolkaIconName, _ title: String, opens wanted: PolkaPieceScreen.Panel) -> some View {
        let open = panel == wanted
        return Button {
            if open {
                panel = nil
            } else {
                PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
                panel = wanted
            }
        } label: {
            PolkaIcon(icon, size: PolkaMeasure.iconShelfQuiet)
                .foregroundStyle(open ? PolkaColor.ink : PolkaColor.textMuted)
        }
        .buttonStyle(PolkaShelfIconStyle(selected: open))
        .help(title)
        .accessibilityLabel(title)
        .polkaSelected(open)
    }
}
