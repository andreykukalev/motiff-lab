import SwiftUI

/// «Крупно» on the piece screen (2.0 stage 3; brief 4.4.9–4.4.11; canvas B-08, B-42): its top bar in the usual one's
/// place, and the lanes over the notes. The place's notes large are the notes' own page (its card, score.css `#focus`);
/// the lanes are the roll's web view (PolkaRhythmModel). The shelf stays as it is: the place, Play, repeat and speed act
/// on the same place.

/// The top bar: the usual one, or in «Крупно» its own: «К нотам» as the way back, the plate «Крупно» before the
/// place's bars, and «Ноты крупно | Полосы».
struct PolkaLargeHeader<Usual: View>: View {
    @ObservedObject var rhythm: PolkaRhythmModel
    @ObservedObject var selection: SelectionModel
    /// The beat the piece's pickup starts on, for a place from the pickup («0.3–4»).
    let pickupBeat: Int?
    let text: UIText
    @ViewBuilder let usual: Usual

    var body: some View {
        if rhythm.open {
            PolkaPieceTopBar(title: selection.selection.map { barsSpan($0.firstBar, $0.lastBar, pickupBeat: pickupBeat) } ?? "",
                             titleSpoken: selection.selection.map { barsText($0.firstBar, $0.lastBar, text) },
                             badge: text["polkaPiece.large"],
                             back: PolkaAction(title: text["polkaPiece.large.back"]) { rhythm.leave() }) {
                PolkaSegments(name: text["polkaPiece.large.view"],
                              options: [PolkaOption(value: PolkaRhythmModel.Large.notes, title: text["polkaPiece.large.notes"]),
                                        PolkaOption(value: PolkaRhythmModel.Large.lanes, title: text["polkaPiece.large.lanes"])],
                              selection: Binding(get: { rhythm.large }, set: { rhythm.enter($0) }))
                    .fixedSize()
            }
            .accessibilityIdentifier("ml-large-bar")
        } else {
            usual
        }
    }
}

/// The notes with the lanes over them while «Крупно» shows lanes: the notes' view stays the same view under them, kept
/// from VoiceOver while it is covered.
struct PolkaLanesOver<Notes: View>: View {
    @ObservedObject var rhythm: PolkaRhythmModel
    let text: UIText
    @ViewBuilder let notes: Notes

    var body: some View {
        let shown = rhythm.open && rhythm.large == .lanes
        notes
            .accessibilityHidden(shown)
            .overlay {
                if shown { PolkaLanes(rhythm: rhythm, roll: rhythm.roll, text: text) }
            }
    }
}

/// The lanes of the place (B-08), or its two hands' rhythm as one strip (B-42), with what the colours mean and the
/// choice of what the lanes show at their foot. The right hand is `ink` and the left `brass` (kit rules, «Весь холст в
/// виде «Лист на пюпитре»»), named in words too, so no hand is told by colour alone.
private struct PolkaLanes: View {
    @ObservedObject var rhythm: PolkaRhythmModel
    @ObservedObject var roll: RollController
    let text: UIText

    var body: some View {
        VStack(spacing: 0) {
            if roll.failed {
                Text(text["polkaPiece.lanes.failed"]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted)
                    .padding(PolkaSpace.lg)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScoreRollView(roll: roll, place: .focus)
            }
            PolkaRule(colour: PolkaColor.hair)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: PolkaSpace.lg) {
                    legend
                    Spacer(minLength: 0)
                    choice.fixedSize()
                }
                VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                    legend
                    choice
                }
            }
            .padding(.horizontal, PolkaSpace.lg)
            .padding(.vertical, PolkaSpace.sm)
        }
        .background(PolkaColor.paper)
        .accessibilityIdentifier("ml-lanes")
    }

    /// «Что показывают полосы»: the notes over the keys, or the rhythm of the two hands.
    private var choice: some View {
        PolkaSegments(name: text["polkaPiece.lanes.what"],
                      options: [PolkaOption(value: PolkaRhythmModel.Lanes.keyboard, title: text["polkaPiece.lanes.keyboard"]),
                                PolkaOption(value: PolkaRhythmModel.Lanes.hands, title: text["polkaPiece.lanes.hands"])],
                      selection: Binding(get: { rhythm.lanes }, set: { rhythm.enterLanes($0) }))
    }

    /// What each colour is; under it, when the app worked the hands out itself, that it did.
    private var legend: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            HStack(spacing: PolkaSpace.md) {
                swatch(PolkaColor.ink, text["polkaPiece.lanes.right"])
                swatch(PolkaColor.brass, text["polkaPiece.lanes.left"])
                if rhythm.lanes == .hands {
                    swatch(PolkaColor.ink, text["polkaPiece.lanes.together"], upright: true)
                    swatch(PolkaColor.textMuted, text["polkaPiece.lanes.beats"], dot: true)
                }
            }
            if rhythm.handsInferred {
                Text(text["polkaPiece.lanes.inferred"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.app)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// A colour's sign and its name: a stroke of a lane, the bridge where the hands meet (`upright`) or a beat's `dot`.
    private func swatch(_ colour: Color, _ name: String, upright: Bool = false, dot: Bool = false) -> some View {
        let width = upright || dot ? PolkaSpace.xs : PolkaSpace.lg
        let height = dot ? PolkaSpace.xs : upright ? PolkaSpace.md : PolkaSpace.sm
        return HStack(spacing: PolkaSpace.xs) {
            RoundedRectangle(cornerRadius: PolkaRadius.xs).fill(colour)
                .frame(width: width, height: height)
                .accessibilityHidden(true)
            Text(name).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).fixedSize()
        }
    }
}
