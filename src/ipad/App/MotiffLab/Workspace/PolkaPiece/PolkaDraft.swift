import Combine
import Foundation

/// An open draft on its sheet (canvas B-11, B-29, DR-04, DR-21…DR-23; brief 4.10): the rows music-core lines up, which one is chosen or compared, what
/// sounds, and its other places, which a draft of an earlier version may have. The one owner of these; `read` asks music-core
/// again after a change of the draft. Nothing of it changes the piece.
@MainActor
final class PolkaDraft: ObservableObject {
    let id: String
    @Published var name: String
    /// From the top; empty before they are read.
    @Published private(set) var rows: [PolkaDraftRow] = []
    /// The row chosen, or the two compared.
    @Published private(set) var choice = PolkaDraftChoice()
    /// The bars it was taken from, and where it is in the piece's notes now: nil when they no longer hold it. Nil before it is read.
    @Published private(set) var from: (bars: BarSpan, inPiece: DraftLanesAnswer.Span?)?
    /// The draft's places when it has more than one, and the one shown.
    @Published private(set) var places: [DraftViewAnswer.Place] = []
    @Published private(set) var place: String?
    /// Why its notes do not show, in words.
    @Published private(set) var problem: String?
    let sound: PolkaDraftSound
    /// The panels round the sheet, put away by a touch of its paper.
    let panels = PolkaPanelsAway()

    private let piece: Int32
    private let text: UIText
    private let notes: PolkaDraftNotes
    var sheet: PolkaDraftSheet { notes.sheet }
    var bars: BarSpan? { from?.bars }
    private var following: Set<AnyCancellable> = []
    /// Which reading is the last: what an earlier one still brings is nobody's.
    private var reading = 0

    init(_ draft: SourceLayers.Draft, piece: Int32, text: UIText) {
        id = draft.id
        name = draft.name
        self.piece = piece
        self.text = text
        sound = PolkaDraftSound(piece: piece, draft: draft.id)
        let sheet = PolkaDraftSheet(), player = sound.player
        notes = PolkaDraftNotes(sheet: sheet, text: text)
        player.$tick.combineLatest(player.$state).sink { tick, state in sheet.position(tick, playing: state == .playing) }.store(in: &following)
        sound.$heard.combineLatest(sound.$repeating).sink { heard, on in if let heard { sheet.passage(heard, once: !on) } }.store(in: &following)
        panels.$away.sink { away in sheet.bare(away) }.store(in: &following)
        if draft.places > 1 { Task { await readPlaces() } }
    }

    var chosen: String? { choice.row }

    /// The row chosen; the try while it is compared.
    var row: PolkaDraftRow? { rows.first { $0.variant == chosen } }

    /// The row `by` rows under the chosen one; nil past an end.
    func neighbour(_ by: Int) -> PolkaDraftRow? {
        guard let at = rows.firstIndex(where: { $0.variant == chosen }), rows.indices.contains(at + by) else { return nil }
        return rows[at + by]
    }

    /// Reads the draft's rows and their notes and shows them; the row chosen stays while it is there, else the last try
    /// is. `wanted`: another place of the draft, or a row to choose; `sounds`: it is heard at once, as a change is.
    func read(place wanted: String? = nil, choosing variant: String? = nil, sounds: Bool = false) async {
        reading += 1
        let mine = reading
        let core = PieceCore(piece: piece)
        let lanes = await core.draftLanes(id, place: wanted ?? place)
        guard let read = lanes.value else { return fails(lanes.message, mine) }
        let notation = await core.draftNotation(id, place: read.place)
        guard let written = notation.value else { return fails(notation.message, mine) }
        guard mine == reading else { return }
        (rows, place) = (PolkaDraftRow.rows(of: read, text), read.place)
        from = (PolkaDraftPlace.bars(of: read.written), read.written.inPiece)
        let shows = await notes.show(PolkaDraftNotes.Read(lanes: read, notes: written, rows: rows))
        guard mine == reading else { return }
        problem = shows ? nil : text["polkaDraft.unread"]
        choose([variant, chosen].compactMap { $0 }.first { one in rows.contains { $0.variant == one } } ?? rows.last?.variant, plays: sounds, again: true)
    }

    private func fails(_ message: String?, _ mine: Int) {
        if mine == reading { problem = message ?? text["polkaDraft.unread"] }
    }

    /// The draft's places by name: only a draft of an earlier version has more than one.
    private func readPlaces() async {
        guard let answer = await PieceCore(piece: piece).openDraft(id).value else { return }
        await MusicCore.run { _ = MusicCore.close(piece: answer.piece) }
        places = answer.draft.places.filter { !$0.bridge }
    }

    // MARK: - The sheet

    /// The sheet's `width`, the last one with none given, and how large the words are: the notes are engraved again.
    func looks(text: Double, width: CGFloat? = nil) {
        Task {
            let shows = await notes.looks(text: text, width: width)
            // Before the first rows are read there is nothing to show, and nothing to say of it.
            if !rows.isEmpty { problem = shows ? nil : self.text["polkaDraft.unread"] }
        }
    }

    // MARK: - The row chosen

    /// A row chosen: the sheet marks it and the sound goes to it; `plays`: the sound starts. `again`: its notes may be others. While two are
    /// compared a try takes the other's place beside what is written.
    func choose(_ variant: String?, plays: Bool = false, again: Bool = false) {
        guard let variant else { return }
        turn(plays: plays, again: again) { $0.choose(variant, in: $1) }
    }

    /// A row's round button: the row that sounds stops, another sounds, alone.
    func play(_ variant: String) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        // Of the two compared the one whose turn it is stops them both.
        if choice.comparing, sound.playing, sound.sounding == variant { return sound.press() }
        turn(plays: true) { choice, rows in
            choice.stop()
            choice.choose(variant, in: rows)
        }
    }

    /// «Сравнить»: what is written and the try in turn, or the try alone again.
    func toggleComparison() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        turn { choice, rows in if choice.comparing { choice.stop() } else { choice.compare(in: rows) } }
    }

    /// What is written and the try `variant`, or the one that was, in `turns`, or as they were.
    func compare(with variant: String? = nil, turns: PolkaDraftChoice.Turns? = nil) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        turn { $0.compare(with: variant, turns: turns, in: $1) }
    }

    /// The choice changed by `change`: the sheet marks it at once, and the sound goes to it where it is of something else.
    private func turn(plays: Bool = false, again: Bool = false, _ change: (inout PolkaDraftChoice, [PolkaDraftRow]) -> Void) {
        let was = choice.asks(of: rows)
        var next = choice
        change(&next, rows)
        if next != choice { choice = next }
        guard let place, let asked = next.asks(of: rows), again || plays || asked != was else { return }
        sheet.choose(asked.row.variant, beside: asked.beside?.variant)
        // One that did not come is asked for again.
        if asked != was || again || sound.failed { sound.turn(to: asked, of: place, plays: plays) } else { sound.press() }
    }

    /// The sheet goes: the sound stops.
    func close() {
        following = []
        sound.close()
    }
}
