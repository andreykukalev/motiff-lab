import SwiftUI

/// «Где ещё звучит эта гармония» (v1.17 plan item 1): the row of the «Понять» stream with music-core's line for the
/// selection's move (its chords and steps, how often it is heard again, or that it is heard nowhere else) and its places,
/// each named by its role in the form with its bars small after it and «Показать в нотах»; «Слушать подряд» plays them each
/// once in turn (the workspace's `PlacesInTurn`), and reads Stop while it does. Only what music-core states (`returns`);
/// the rules of when it shows are `InsightsController.returnsShown`, `hearInTurn`, `inTurn`.
struct HarmonyReturnsRow: View {
    let fact: Fact
    @ObservedObject var insights: InsightsController
    let text: UIText

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            Text(fact.claim).dsType(.body).foregroundStyle(Color.ds("ink")).fixedSize(horizontal: false, vertical: true)
            ForEach(Array(fact.places.indices), id: \.self) { index in
                VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
                    PlaceLine(fact: fact, index: index, insights: insights, text: text)
                    Button(text["circle.show"]) { insights.choosePlace(index, of: fact) }
                        .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                }
            }
            HStack(spacing: CGFloat.ds("s-2")) {
                // The chords are the harmony finder's: said as assumed, as the harmony's facts are.
                Tag(text: text["term.certainty.\(fact.certainty)"], kind: fact.certainty == "detected" ? .detected : .assumed)
                if !fact.places.isEmpty {
                    let sounding = insights.inTurn != nil
                    Button { insights.hearInTurn() } label: {
                        Label { Text(text[sounding ? "dna.stop" : "returns.inTurn"]) } icon: {
                            Icon(name: sounding ? "pause" : "play", size: CGFloat.ds("icon-s"))
                        }
                    }
                    .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
                    .accessibilityHint(text["returns.inTurnHint"])
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }
}
