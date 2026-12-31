import SwiftUI

/// What «Ритм» holds in its card of «Инструменты» (canvas B-41, B-43; brief 4.4.12–4.4.14): «Ритм без высоты» sounds the chosen place
/// as its rhythm alone, each hand on one sound (PolkaRhythmModel; the shelf's repeat, speed and hand work on as usual); «Счёт над
/// нотами» writes the count over the notes, where its switch says (B-43, TL-03; PolkaWhereShown); «Ритм двух рук одной полосой» is a view of the window «Падающие ноты»; «Как устроен
/// ритм этого места» opens what the app reads of it (B-45, PolkaRhythmFacts), and stands only where the app has something to say. The rhythm
/// alone is the place's, so without one it cannot act and the first line says so with the way to choose one
/// (PolkaNoPlaceLine).
struct PolkaRhythmContents: View {
    let session: PolkaPieceSession
    @ObservedObject var rhythm: PolkaRhythmModel
    @ObservedObject var findings: PolkaRhythmFindings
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
        findings = session.tools.rhythm.findings
        selection = session.score.selectionModel
        self.soundWaits = soundWaits
        self.hands = hands
        self.facts = facts
    }

    private var text: UIText { session.text }

    /// Why a row cannot act: no place is chosen.
    private var waits: String? { PolkaNoPlaceLine.waits(selection.selection, text) }

    /// Where the count stands, or that there is none.
    private var countDetail: String {
        if rhythm.counting, rhythm.noMeter { return "polkaPiece.rhythm.counting.noMeter" }
        let top = rhythm.countAt.stretch(hasPlace: selection.chosen != nil) == .pageTop
        return top ? "polkaPiece.rhythm.counting.top" : "polkaPiece.rhythm.counting.detail"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if selection.selection == nil { PolkaNoPlaceLine(session: session).polkaToolRow() }
            PolkaToggle(title: text["polkaPiece.rhythm.alone"], detail: text["polkaPiece.rhythm.alone.detail"],
                        isOn: Binding(get: { rhythm.alone }, set: { rhythm.soundAlone($0) }), unavailable: waits ?? soundWaits)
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
            // Only where the app has something to say of the place's rhythm (brief 7.1 rule 19).
            if findings.facts?.isEmpty == false {
                PolkaToolLink(title: text["polkaPiece.rhythm.facts"], detail: text["polkaPiece.rhythm.facts.hint"], action: facts)
            }
        }
        .task(id: selection.selection.map { $0.onset..<$0.end }) { await findings.read() }
    }
}
