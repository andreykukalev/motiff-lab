import SwiftUI

/// One action the assistant does by the musician's words: the same call of the same model its button makes. A new action
/// is a new type and its line in `PolkaAssistantActs.all`.
@MainActor
protocol PolkaAct {
    /// What it changes, which «Вернуть как было» puts back.
    var changes: Set<PolkaActPart> { get }
    /// Whether the cursor is what it is asked to move; others only take it along.
    var asksCursor: Bool { get }
    /// Whether what it does is seen in the notes alone, so over the piece's PDF they show again.
    var seenInNotes: Bool { get }
    /// Does `action` as music-core wrote it (docs/facade-contract.md, step A5): what was done, or why it could not be.
    func perform(_ action: JSONValue, in piece: PolkaActState) async -> PolkaDeed
}

extension PolkaAct {
    var asksCursor: Bool { false }
    var seenInNotes: Bool { false }
}

/// The place an action names: bars, or one of the musician's own phrases or parts.
@MainActor
struct PolkaAskedPlace {
    let ticks: Range<Double>
    /// The bars it touches.
    let bars: ClosedRange<Int>
    let own: PhrasePlace?

    init?(_ place: JSONValue?, in piece: PolkaActState) {
        guard let place, let bars = place.bars, let onset = place["onset"]?.int, let end = place["end"]?.int, onset < end else { return nil }
        ticks = Double(onset)..<Double(end)
        self.bars = bars
        let unit = place["phrase"]?.int.flatMap { piece.score.selectionModel.phrases?.unit($0) }
        let letter = place["part"]?.string
        let part = unit?.parts.first { $0.letter == letter }
        own = letter != nil && part == nil ? nil : unit.map { PhrasePlace(unit: $0, part: part) }
    }

    /// What selects it.
    var span: Range<Double> { own?.span ?? ticks }

    /// As the app's line names it: «Тема, 1–8», «5–8», «4.3–8».
    func words(in piece: PolkaActState) -> PolkaActPlace {
        let text = piece.session.text
        let address = piece.player.barBeats.address(of: ticks, bars: bars)
        return PolkaActPlace(name: PlaceName.of(own, at: address, titled: true, text), spokenBars: address.words(text))
    }

    /// Whether `selection` is this place.
    func isChosen(_ selection: ScoreSelection?) -> Bool {
        selection.map { $0.onset..<$0.end } == span
    }
}
