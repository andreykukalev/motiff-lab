import SwiftUI

/// What stands under the assistant's header (canvas B-04, NT-16): what the next question is about, always there, the place
/// chosen in the notes or «Вся пьеса»; over the list of conversations the way back to the open one (B-132).
struct PolkaAssistantAbout: View {
    let session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var desk: AssistantDesk
    @Binding var listing: Bool
    @State private var taking = false
    /// From a window back to the notes, where the place shows.
    @Environment(\.polkaPanelLeave) private var leave

    private var text: UIText { session.text }

    var body: some View {
        Group {
            if listing {
                PolkaPanelBackButton(back: PolkaPanelBack(title: text["polkaPiece.assistant.toChat"],
                                                          spoken: text["polkaPiece.assistant.toChat.spoken"]) { listing = false })
                    .padding(.leading, PolkaBarMeasure.backLead)
            } else {
                chip.padding(.horizontal, PolkaSpace.lg).padding(.bottom, PolkaSpace.md)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(PolkaColor.paper)
        .overlay(alignment: .bottom) { PolkaAssistantRule() }
    }

    /// Dark words in both themes: amber is the same in both.
    private var chip: some View {
        let place = PolkaPieceAssistant(session).place
        return HStack(spacing: 0) {
            if let place {
                Button(action: show) { words(place).padding(.trailing, PolkaSpace.xs) }
                    .buttonStyle(PolkaPressStyle(cornerRadius: PolkaSize.contextChipRadius))
                    .accessibilityLabel(text.format("polkaPiece.assistant.about.show", place.said))
                    .accessibilityIdentifier("ml-assistant-about")
                Button { choose(wholePiece: true) } label: {
                    PolkaIcon(.x, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.onBrass)
                        .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                }
                .buttonStyle(PolkaPressStyle(cornerRadius: PolkaSize.contextChipRadius))
                .accessibilityLabel(text.format("polkaPiece.assistant.about.remove", place.spoken ?? place.name))
                .accessibilityIdentifier("ml-assistant-about-remove")
            } else {
                whole
            }
        }
        .background(PolkaColor.contextChip, in: RoundedRectangle(cornerRadius: PolkaSize.contextChipRadius))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["polkaPiece.assistant.about"])
    }

    /// «Вся пьеса»: a touch offers the place chosen in the notes, if there is one.
    @ViewBuilder private var whole: some View {
        let name = words(PolkaPieceAssistant.wholePiece(text)).padding(.trailing, PolkaSpace.md)
        if let chosen = selection.selection {
            Button { taking = true } label: { name }
                .buttonStyle(PolkaPressStyle(cornerRadius: PolkaSize.contextChipRadius))
                .accessibilityHint(text["polkaPiece.assistant.about.take"])
                .accessibilityIdentifier("ml-assistant-about")
                .polkaPopover(isPresented: $taking) { offer(session.panelPlace(chosen)) }
        } else {
            name.accessibilityElement(children: .combine).accessibilityIdentifier("ml-assistant-about")
        }
    }

    private func words(_ place: PolkaPanelPlace) -> some View {
        HStack(spacing: PolkaSpace.sm) {
            PolkaIcon(.note, size: PolkaMeasure.iconMedium)
            Text(place.name).polkaText(place.handwritten ? PolkaType.handPlace : PolkaType.label).lineLimit(1)
                .minimumScaleFactor(PolkaBar.leastScale)
            if !place.bars.isEmpty { Text(place.bars).polkaText(PolkaType.label).lineLimit(1).fixedSize() }
        }
        .foregroundStyle(PolkaColor.onBrass)
        .padding(.leading, PolkaSpace.md)
        .frame(minHeight: PolkaSize.contextChipHeight)
    }

    private func offer(_ place: PolkaPanelPlace) -> some View {
        PolkaChoiceRow(title: text["polkaPiece.assistant.about.take"], detail: [place.name, place.bars].filter { !$0.isEmpty }.joined(separator: " "),
                       chosen: false) { choose(wholePiece: false) }
            .accessibilityLabel([text["polkaPiece.assistant.about.take"], place.said].joined(separator: ": "))
            .frame(width: PolkaMeasure.conversationMenu)
    }

    private func choose(wholePiece: Bool) {
        taking = false
        desk.choose(wholePiece: wholePiece, selection: selection.selection)
    }

    private func show() {
        PolkaPieceAssistant(session).showPlace()
        leave?()
    }
}

/// The line between the assistant's white top or foot and the sand between them.
struct PolkaAssistantRule: View {
    var body: some View {
        Rectangle().fill(PolkaAssistantMeasure.line).frame(height: PolkaMeasure.controlBorderWidth)
    }
}
