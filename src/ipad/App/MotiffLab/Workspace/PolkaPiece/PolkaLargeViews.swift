import SwiftUI

/// «Крупно» on the piece screen (2.0 stage 3; brief 4.4.9–4.4.11; canvas B-08, B-42): its top bar in the usual one's
/// place, and the lanes under the notes (PolkaLanes). The place's notes large are the notes' own page (its card,
/// score.css `#focus`). The shelf stays as it is: the place, Play, repeat and speed act
/// on the same place.

/// The top bar: the usual one, or in «Крупно» its own: «К нотам» as the way back, the plate «Крупно» before the
/// place's bars, and «Ноты крупно | Полосы».
struct PolkaLargeHeader<Usual: View>: View {
    @ObservedObject var rhythm: PolkaRhythmModel
    @ObservedObject var selection: SelectionModel
    /// The piece's beats, which the place's address is told by.
    let beats: BarBeats
    /// The beats of the count, over the place's bars while it goes, as over the title in the usual bar.
    let counting: PolkaCounting
    let text: UIText
    @ViewBuilder let usual: Usual

    var body: some View {
        if rhythm.open {
            PolkaPieceTopBar(title: selection.selection?.address(in: beats).text ?? "",
                             titleSpoken: selection.selection?.address(in: beats).words(text),
                             plate: text["polkaPiece.large"], counting: counting,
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

/// The size of the place's notes (canvas IN-11): smaller, larger and «Авто», which fits them to the screen. The panels
/// away, the row stays as clean paper, so the notes never move, and a touch of it brings the panels back.
private struct PolkaLargeSize: View {
    @ObservedObject var sizing: LargeNotesModel
    @ObservedObject var panels: PolkaPanelsAway
    let text: UIText

    var body: some View {
        let name = text["polkaPiece.zoom.notes"]
        HStack(spacing: PolkaSpace.sm) {
            PolkaZoomSteps(sign: .horiz, name: name,
                           smaller: PolkaAction(title: text.format("polkaPiece.zoom.smaller", name)) { sizing.shrink() },
                           larger: PolkaAction(title: text.format("polkaPiece.zoom.larger", name)) { sizing.grow() },
                           canShrink: sizing.fit?.smaller != nil, canGrow: sizing.fit?.larger != nil,
                           value: sizing.fit.map { text.format("polkaPiece.zoom.lines", $0.lines.formatted(.number.locale(text.locale))) } ?? "")
                .accessibilityIdentifier("ml-zoom-notes")
            PolkaAutoButton(title: text["polkaPiece.zoom.auto"], hint: text["polkaPiece.zoom.auto.hint"], isOn: sizing.size == .auto) {
                sizing.fitAgain()
            }
            .accessibilityIdentifier("ml-zoom-auto")
        }
        .polkaAway(panels.away)
        .padding(.horizontal, PolkaSpace.lg)
        .padding(.vertical, PolkaSpace.xs)
        .frame(maxWidth: .infinity, minHeight: PolkaSize.zoomRow, alignment: .trailing)
        .background(PolkaColor.paper)
        .overlay { if panels.away { PolkaCleanPaper(touched: panels.bringBack) } }
    }
}

/// The place's notes with their size over them, or with their lanes under them while «Крупно» shows lanes (B-08): the
/// notes' view stays the same view, with a lower room. The panels away, all stay where they are (BP-06).
struct PolkaLanesUnder<Notes: View>: View {
    @ObservedObject var rhythm: PolkaRhythmModel
    let panels: PolkaPanelsAway
    let player: Player
    let text: UIText
    /// The sound's position bars later or earlier inside the place: VoiceOver's way to lead the lanes.
    let moveSound: (_ bars: Int) -> Void
    @ViewBuilder let notes: Notes

    var body: some View {
        let shown = rhythm.open && rhythm.large == .lanes
        GeometryReader { room in
            VStack(spacing: 0) {
                if rhythm.open, !shown { PolkaLargeSize(sizing: rhythm.sizing, panels: panels, text: text) }
                notes.frame(height: shown ? room.size.height * PolkaLaneMeasure.notesShare : nil).frame(maxHeight: shown ? nil : .infinity)
                if shown { PolkaLanes(rhythm: rhythm, roll: rhythm.falling.roll, panels: panels, player: player, text: text, moveSound: moveSound) }
            }
        }
    }
}
