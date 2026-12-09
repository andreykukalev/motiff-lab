import SwiftUI

/// The card at the selection, where the page places it (the web app's menuPlace, ds.css `.menu` surface): what the
/// selection's actions on the shelf (`SelectionActions`) open there, a Note's or a Bookmark's card, the fingering
/// suggestion (v1.10), the assistant at the selection (#582 items 17.2 and 17.4), and the phrase an edit changed with its
/// new boundaries offered (ScorePhraseEdits.swift). Nothing while none is open: the selection's actions are the shelf's
/// since v1.11 (plan item 2, the lead's decision 6), so nothing floats over the next system. Dragged aside it stays there
/// (`MenuDrag`).
struct SelectionCard: View {
    @ObservedObject var score: ScoreController
    @ObservedObject var selectionModel: SelectionModel
    @ObservedObject var marksModel: MarksModel
    @ObservedObject var contents: ContentsController
    let text: UIText
    /// Piano fingering (v1.10): its card while a suggestion is open for the selection.
    @ObservedObject var fingering: FingeringModel
    /// An answer's link, action or question to ask next of the assistant at the selection: the screen routes it
    /// (`ScoreScreenContent.answerAction`), a question to ask next excepted, asked here.
    let act: (AnswerAction) -> Void
    @EnvironmentObject private var account: Account
    @EnvironmentObject private var assistant: AssistantController

    var body: some View {
        Group {
            if marksModel.noteDraft != nil {
                NoteCard(marksModel: marksModel, text: text)
                    .frame(width: 320)
                    .padding(CGFloat.ds("s-3"))
                    .modifier(CardSurface())
            } else if let draft = contents.draft, draft.id == nil {
                BookmarkCard(contents: contents, text: text) {
                    let selection = selectionModel.selection
                    let title = score.bookmarkTitle
                    Task { await contents.save(over: selection, defaultTitle: title) }
                }
                .frame(width: 300)
                .padding(.vertical, CGFloat.ds("s-3"))
                .padding(.horizontal, CGFloat.ds("s-4"))
                .modifier(CardSurface())
            } else if fingering.passage != nil, selectionModel.selection != nil {
                // The fingering suggestion at the selection (v1.10, the fingering spec item 3).
                FingeringCard(fingering: fingering, text: text, own: score.ownFingersShown, choose: { score.chooseFingering($0) }, keep: { score.keepFingering() }, close: { score.closeFingering() })
            } else if assistant.here != nil, selectionModel.selection != nil {
                // The assistant at the selection (#582 items 17.2 and 17.4).
                AssistantHereCard(assistant: assistant, score: score, selectionModel: selectionModel, text: text, ask: askHere, act: act)
            } else if let offer = selectionModel.phraseOffer {
                // The phrase the selection was changed by an edit: its new boundaries offered (ScorePhraseEdits.swift).
                PhraseOfferCard(score: score, offer: offer, text: text)
                    .padding(.horizontal, CGFloat.ds("s-2"))
                    .padding(.vertical, CGFloat.ds("s-1"))
                    .modifier(CardSurface())
            }
        }
        .dsShadow("shadow-menu")
        .fixedSize()
        .background {
            GeometryReader { proxy in
                Color.clear
                    .onAppear { score.menuSize(proxy.size) }
                    .onChange(of: proxy.size) { _, size in score.menuSize(size) }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["menu.label"])
    }

    private func askHere(_ question: String) {
        guard let role = assistant.here?.role, let ask = AssistantHereCard.ask(score: score, text: text, role: role, relay: account.assistant) else { return }
        Task { await assistant.askHere(question, about: ask) }
    }
}

/// The card's surface (ds.css `.menu`): the raised surface, the large radius and a hairline.
private struct CardSurface: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(Color.ds("surface-2"), in: RoundedRectangle(cornerRadius: CGFloat.ds("r-l")))
            .overlay(RoundedRectangle(cornerRadius: CGFloat.ds("r-l")).strokeBorder(Color.ds("hairline")))
    }
}
