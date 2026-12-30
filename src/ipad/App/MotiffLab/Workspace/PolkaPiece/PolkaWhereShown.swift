import SwiftUI

/// Where a tool's marks stand in the notes (canvas TL-03; instruction of 30 December, part 10, «Где показывать счёт и названия нот»): the count
/// over the notes and the names of the notes, each with its own. The musician's place as soon as there is one, unless they asked for the
/// whole piece; with none, what the tool shows then (`rest`). Not saved: it is as the musician left it until they leave the piece.
struct PolkaShownWhere: Equatable {
    enum Stretch: Hashable {
        /// The page's first line and the lines where the count changes: the count's alone.
        case pageTop
        /// The place the musician chose.
        case chosen
        case piece
    }

    /// What the tool shows with no place chosen.
    let rest: Stretch
    private var wanted = Stretch.chosen

    init(rest: Stretch) { self.rest = rest }

    /// Whether the marks are of the whole piece whatever place is chosen.
    var isPieceAlways: Bool { wanted == .piece }

    /// Where the marks stand now, `hasPlace` when the musician has chosen a place.
    func stretch(hasPlace: Bool) -> Stretch { wanted == .chosen && !hasPlace ? rest : wanted }

    /// A segment touched.
    mutating func choose(_ stretch: Stretch) { wanted = stretch }

    /// The musician chose a place, another one too: the marks go to it, unless they are of the whole piece.
    mutating func placeChosen() {
        if wanted != .piece { wanted = .chosen }
    }
}

/// The switch under a tool that is on: where its marks stand (canvas TL-03). With no place chosen «Выбранное» is pale, a line says how to
/// get it, and a touch of it tells the same and switches nothing.
struct PolkaWhereShown: View {
    let session: PolkaPieceSession
    let shown: PolkaShownWhere
    let identifier: String
    let choose: (PolkaShownWhere.Stretch) -> Void
    @ObservedObject var selection: SelectionModel

    init(session: PolkaPieceSession, shown: PolkaShownWhere, identifier: String, choose: @escaping (PolkaShownWhere.Stretch) -> Void) {
        self.session = session
        self.shown = shown
        self.identifier = identifier
        self.choose = choose
        selection = session.score.selectionModel
    }

    private var text: UIText { session.text }

    /// Why «Выбранное» cannot be chosen, told on the notes' line; nil with a place.
    private var waits: PolkaAction? {
        guard selection.chosen == nil else { return nil }
        let words = text["polkaPiece.where.chosen.first"]
        return PolkaAction(title: words) { session.show(PolkaSessionNotice(text: words, lasts: PolkaToolMeasure.whereTold)) }
    }

    private var options: [PolkaOption<PolkaShownWhere.Stretch>] {
        let top = PolkaOption(value: PolkaShownWhere.Stretch.pageTop, title: text["polkaPiece.where.pageTop"])
        return (shown.rest == .pageTop ? [top] : []) + [
            PolkaOption(value: .chosen, title: text["polkaPiece.where.chosen"], waits: waits),
            PolkaOption(value: .piece, title: text["polkaPiece.where.piece"]),
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            PolkaSegments(name: text["polkaPiece.where"], options: options, height: PolkaToolMeasure.whereSegment,
                          selection: Binding(get: { shown.stretch(hasPlace: selection.chosen != nil) }, set: choose))
                .environment(\.polkaWindowTones, true)
                .accessibilityIdentifier(identifier)
            if selection.chosen == nil {
                Text(text["polkaPiece.where.chosen.how"]).polkaText(PolkaType.cardKey).foregroundStyle(PolkaColor.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, PolkaSpace.xs)
    }
}
