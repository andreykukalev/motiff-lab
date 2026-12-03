import SwiftUI

/// «Гриф» in the bottom drawer, in place of the piano roll while the guitar version shows (version 1.9, и-2; UX «Гитара в
/// приложении» 1а: «Кнопка ролла открывает «Гриф» вместо клавиатуры»; the mockup g3-fretboard): its head (the name, the
/// selection's bars and places, the tuning and the capo, Clear selection, «Свернуть»), the board (`FretboardBoard`) and
/// a line saying what sounds. It follows the playhead as the player moves it, playing, scrubbed or sought; a tap on a lit
/// place selects its note on the score, through the one selection (`ScoreController.selectNotes`).
struct FretboardDrawer: View {
    let fretboard: Fretboard
    @ObservedObject var player: Player
    @ObservedObject var score: ScoreController
    @ObservedObject var selectionModel: SelectionModel
    let text: UIText
    let close: () -> Void

    var body: some View {
        let board = fretboard.at(player.tick, selection: selectionModel.selection, voices: player.guitarVoicesHeard ?? .all)
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            head(board)
            FretboardBoard(board: board, pick: pick)
                .equatable()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(text["fretboard.heading"])
                .accessibilityValue(board.line(text))
                .accessibilityActions {
                    ForEach(board.spots.filter(\.lit), id: \.position) { spot in
                        Button(text.format("fretboard.select", FretboardFrame.words(spot.position, text))) { pick(spot) }
                    }
                }
            Text(board.line(text))
                .dsType(.label)
                .foregroundStyle(Color.ds("ink-2"))
                .lineLimit(2)
                .accessibilityHidden(true)
        }
    }

    /// The head as the roll's (#521 18): the name first, the place in the room left, cut short rather than pushing a
    /// control, then Clear selection and «Свернуть».
    private func head(_ board: FretboardFrame) -> some View {
        HStack(spacing: CGFloat.ds("s-2")) {
            Text(text["fretboard.heading"]).dsType(.bodyStrong).foregroundStyle(Color.ds("ink")).lineLimit(1).fixedSize()
            Text(board.place(selection: selectionModel.selection, text))
                .dsType(.label)
                .foregroundStyle(Color.ds("ink-2"))
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
            DrawerClearSelection(shown: selectionModel.selection != nil, live: true, text: text) { score.clearSelection() }
            Button(action: close) {
                Icon(name: "chevd")
            }
            .buttonStyle(RollHeadStyle(round: true))
            .accessibilityLabel(text["roll.collapse"])
            .accessibilityHint(text["fretboard.collapseHint"])
            .help(text["roll.collapse"])
        }
    }

    /// A place tapped: what it selects (`FretboardFrame.pick`, E-guitar-11) becomes the selection.
    private func pick(_ spot: FretboardFrame.Spot?) {
        guard let picked = FretboardFrame.pick(spot, selection: selectionModel.selection) else { return }
        score.selectNotes(picked.notes, replaces: picked.replaces)
    }
}
