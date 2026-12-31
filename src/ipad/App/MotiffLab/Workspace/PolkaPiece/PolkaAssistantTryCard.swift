import SwiftUI

/// What the assistant offers for the draft (canvas DR-14, B-53; brief 4.14.7), under its answer: in words what the try would be, «Не надо» and
/// «Положить пробой», and «Послушать» before either. The newest one shows on the sheet by itself; only the musician puts it. Decided on, or away from
/// the draft it is of, one line says how it stands.
struct PolkaAssistantTryCard: View {
    let proposal: AssistantPlaceProposal
    /// It is the last thing offered.
    let newest: Bool
    @ObservedObject var drafts: PolkaDrafts
    let conversations: AssistantConversations
    let text: UIText

    var body: some View {
        PolkaAssistantCard {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                if let title = proposal.title { Text(title).polkaText(PolkaType.answerLead).accessibilityAddTraits(.isHeader) }
                if !proposal.explanation.isEmpty { PolkaAssistantLine(words: proposal.explanation) }
                if proposal.state != .proposed {
                    line(proposal.state == .accepted ? "polkaDraft.asked.put" : "polkaDraft.asked.left")
                } else if let draft = drafts.open, draft.id == proposal.draft, let shown = proposal.shown {
                    PolkaAssistantTryChoice(proposal: proposal, offer: shown, newest: newest, draft: draft, sound: draft.sound, offers: drafts.offers,
                                            conversations: conversations, text: text)
                } else {
                    line("polkaDraft.asked.elsewhere")
                }
            }
        }
    }

    private func line(_ key: String) -> some View {
        PolkaAssistantLine(words: text[key], style: PolkaType.caption, colour: PolkaColor.textMuted)
    }
}

/// The offer still to be decided on, over the draft it is of.
private struct PolkaAssistantTryChoice: View {
    let proposal: AssistantPlaceProposal
    let offer: DraftOffer
    let newest: Bool
    @ObservedObject var draft: PolkaDraft
    @ObservedObject var sound: PolkaDraftSound
    @ObservedObject var offers: PolkaDraftOffers
    let conversations: AssistantConversations
    let text: UIText

    var body: some View {
        if draft.place == proposal.place {
            PolkaDecisionButtons(refuse: PolkaAction(title: text["polkaPiece.assistant.remember.no"], perform: leave),
                                 accept: PolkaAction(title: text["polkaDraft.offer.put"], perform: put), id: "ml-assistant-try")
            PolkaRule()
            let sounds = sound.playing && offers.shown == offer && draft.row?.offered == true
            PolkaAssistantActionButton(title: text[sounds ? "polkaDraft.offer.pause" : "polkaDraft.asked.hear"], icon: sounds ? .pause : .play) { offers.hear(offer) }
                .accessibilityIdentifier("ml-assistant-try-hear")
                .task(id: newest) { if newest { offers.show(offer) } }
        } else {
            PolkaAssistantLine(words: text["polkaDraft.asked.elsewhere"], style: PolkaType.caption, colour: PolkaColor.textMuted)
        }
    }

    private func leave() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        if offers.shown == offer { offers.clear() }
        conversations.decide(proposal: proposal.id, .cancelled)
    }

    /// The panel stays: what was offered is a try by now, and the next question may be about it.
    private func put() {
        offers.put(offer, words: text["polkaDraft.asked.put"]) { [conversations, id = proposal.id] has in
            conversations.decide(proposal: id, has ? .accepted : .proposed)
        }
    }
}
