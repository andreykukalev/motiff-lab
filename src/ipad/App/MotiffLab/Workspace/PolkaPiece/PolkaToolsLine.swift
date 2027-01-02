import Combine
import Foundation

/// What the tools take with no place chosen (kit behaviour, «Инструменты без выбора места»; canvas IN-32): the line of the notes with the
/// cursor, or the own phrase it stands in (PolkaPlaceAtCursor). A tool that opens, and «Спрятать ноты», take it for their
/// place (`take`), with no step of the musician's: the cursor stays, nothing sounds. It is the tools' only while the cursor is in it: put
/// elsewhere, it brings the open tool the line it is on now, and with no tool open there is no place again. What works in the
/// place holds it (`holds`); a place the musician chooses is theirs.
@MainActor
final class PolkaToolsLine: ObservableObject {
    /// The cursor was put out of it while it is held.
    @Published private(set) var left = false
    /// Whether something works in the place: its notes are hidden, a take is recorded, its chords sound, the lanes show it.
    var holds: () -> Bool = { false }
    /// What sounds with a place, the bar before it too («+1 перед местом»): a pause there does not leave the line.
    var sounding: (Range<Double>) -> Range<Double> = { $0 }
    /// A tool is open.
    private var needed = false
    /// It opened while the notes sounded, and takes its line as they stop: what sounds never changes by itself.
    private var waits = false
    private let score: ScoreController
    private let player: Player
    private let atCursor: PolkaPlaceAtCursor
    private var following: Set<AnyCancellable> = []

    init(score: ScoreController, player: Player, atCursor: PolkaPlaceAtCursor) {
        self.score = score
        self.player = player
        self.atCursor = atCursor
    }

    /// The place chosen for the tools (`SelectionModel.taken`); nil for none, and for one the musician chose.
    var taken: Range<Double>? { score.selectionModel.taken }

    private var chosen: Range<Double>? { score.selectionModel.selection.map { $0.onset..<$0.end } }

    /// Follows the cursor, the place and, by `released`, the end of what held it. Once, from the session's `wire`.
    func wire(released: AnyPublisher<Void, Never>) {
        score.selectionModel.chose.sink { [weak self] in self?.cursorIsBack() }.store(in: &following)
        // On the next turn, once what changed is set; while the notes sound nothing is asked.
        player.$tick.removeDuplicates().map { _ in () }.merge(with: player.$state.removeDuplicates().map { _ in () }).merge(with: released)
            .filter { [weak self] in self.map { $0.taken != nil || $0.waits } ?? false }
            .sink { [weak self] in Task { await self?.follow() } }.store(in: &following)
    }

    /// A tool opened (`true`), or none is open. Chooses the line for it where no place is chosen.
    func need(_ tool: Bool) {
        needed = tool
        waits = tool && chosen == nil
        if waits { Task { await follow() } }
    }

    /// The line with the cursor chosen where no place is. Whether there is a place now.
    func take() async -> Bool {
        waits = false
        guard chosen == nil else { return true }
        guard let place = await atCursor.place(), chosen == nil else { return chosen != nil }
        await choose(place.ticks)
        return chosen != nil
    }

    /// What a tool does in its place, once there is one: the line with the cursor where the musician chose none.
    func inPlace(_ act: @escaping @MainActor () async -> Void) {
        Task { if await take() { await act() } }
    }

    private func choose(_ ticks: Range<Double>) async {
        left = false
        await score.select(request: ScoreController.spanRequest(ticks.lowerBound, ticks.upperBound), step: false, byTool: true)
    }

    private func follow() async {
        guard player.state == .stopped, player.drag == nil else { return }
        if waits {
            _ = await take()
            return
        }
        guard let taken else { return }
        let out = !sounding(taken).contains(player.tick)
        guard out, !holds() else {
            if left != out { left = out }
            return
        }
        let next = needed ? await atCursor.place() : nil
        guard self.taken == taken else { return }
        if let next {
            if next.ticks != taken { await choose(next.ticks) }
        } else {
            cursorIsBack()
            score.clearSelection(step: false)
        }
    }

    /// No line is held with the cursor out of it.
    private func cursorIsBack() {
        if left { left = false }
    }
}

extension PolkaToolsLine {
    /// The line as the row of a tool's panel writes it: «Строка 6–12», «где курсор» beside it while the cursor is there.
    nonisolated static func row(at address: BarSpan, left: Bool, _ text: UIText) -> PolkaPanelPlace {
        PolkaPanelPlace(name: text.format("polkaPiece.toolsLine.taken", address.text), handwritten: false, bars: left ? "" : text["polkaPiece.toolsLine.cursor"],
                        spoken: text.format("polkaPiece.toolsLine.taken.spoken", address.words(text)), offered: true)
    }

    /// The same under a tool's name on its card: «строку 6–12, где курсор», of an own phrase «фразу 3, где курсор».
    nonisolated static func detail(_ own: PhrasePlace?, at address: BarSpan, left: Bool, _ text: UIText) -> PolkaToolDetail {
        let shown, spoken: String
        if let own {
            shown = text.format(own.part == nil ? "polkaPiece.toolsLine.phrase" : "polkaPiece.toolsLine.part", own.number)
            spoken = shown
        } else {
            shown = text.format("polkaPiece.toolsLine.line", address.text)
            spoken = text.format("polkaPiece.toolsLine.line.spoken", address.words(text))
        }
        let cursor = left ? "" : ", " + text["polkaPiece.toolsLine.cursor"]
        return PolkaToolDetail(shown: shown + cursor, spoken: spoken + cursor)
    }
}
