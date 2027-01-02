import SwiftUI

/// What «Ритм» holds in its card of «Инструменты» (canvas B-41, B-43; brief 4.4.12–4.4.14): «Ритм без высоты» sounds the chosen place
/// as its rhythm alone, each hand on one sound (PolkaRhythmModel; the shelf's repeat, speed and hand work on as usual); «Счёт над
/// нотами» writes the count over the notes, where its switch says (B-43, TL-03; PolkaWhereShown); «Ритм двух рук одной полосой» is a view of the panel «Падающие ноты»; «Как устроен
/// ритм этого места» opens what the app reads of it (B-45, PolkaRhythmFacts). The rhythm
/// alone and what it is made of are the place's: with none chosen they take the line with the cursor (PolkaToolsLine; TL-03).
struct PolkaRhythmContents: View {
    let session: PolkaPieceSession
    @ObservedObject var rhythm: PolkaRhythmModel
    @ObservedObject var selection: SelectionModel
    /// Why nothing can sound yet.
    let soundWaits: String?
    /// Opens the two hands' rhythm over the notes.
    let hands: () -> Void
    /// Opens «Ритм места» in the panel's place.
    let facts: () -> Void

    init(session: PolkaPieceSession, soundWaits: String?, hands: @escaping () -> Void, facts: @escaping () -> Void) {
        self.session = session
        rhythm = session.tools.rhythm
        selection = session.score.selectionModel
        self.soundWaits = soundWaits
        self.hands = hands
        self.facts = facts
    }

    private var text: UIText { session.text }

    private var alone: Binding<Bool> {
        Binding { rhythm.alone } set: { on in
            if on { session.offers.line.inPlace { rhythm.soundAlone(true) } } else { rhythm.soundAlone(false) }
        }
    }

    /// Where the count stands, or that there is none.
    private var countDetail: String {
        if rhythm.counting, rhythm.noMeter { return "polkaPiece.rhythm.counting.noMeter" }
        let top = rhythm.countAt.stretch(hasPlace: selection.chosen != nil) == .pageTop
        return top ? "polkaPiece.rhythm.counting.top" : "polkaPiece.rhythm.counting.detail"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PolkaToggle(title: text["polkaPiece.rhythm.alone"], detail: text["polkaPiece.rhythm.alone.detail"],
                        isOn: alone, unavailable: soundWaits)
                .polkaToolRow()
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                PolkaToggle(title: text["polkaPiece.rhythm.counting"], detail: text[countDetail],
                            isOn: Binding(get: { rhythm.counting }, set: { rhythm.count($0) }))
                    .accessibilityIdentifier("ml-rhythm-count")
                if rhythm.counting {
                    PolkaWhereShown(session: session, shown: rhythm.countAt, identifier: "ml-count-where") { rhythm.count(at: $0) }
                }
            }
            .polkaToolRow()
            PolkaToolLink(title: text["polkaPiece.rhythm.hands"], detail: text["polkaPiece.rhythm.hands.detail"], action: hands)
                .accessibilityIdentifier("ml-rhythm-hands")
            PolkaToolLink(title: text["polkaPiece.rhythm.facts"], detail: text["polkaPiece.rhythm.facts.hint"]) { session.offers.line.inPlace { facts() } }
                .accessibilityIdentifier("ml-rhythm-facts-open")
        }
    }
}
