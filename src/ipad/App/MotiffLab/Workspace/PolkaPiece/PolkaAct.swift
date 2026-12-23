import SwiftUI

/// One action the assistant does by the musician's words: the same call of the same model its button makes. A new action
/// is a new type and its line in `PolkaAssistantActs.all`.
@MainActor
protocol PolkaAct {
    /// What it changes, which «Вернуть как было» puts back.
    var changes: Set<PolkaActPart> { get }
    /// Whether the cursor is what it is asked to move; others only take it along.
    var asksCursor: Bool { get }
    /// Does `action` as music-core wrote it (docs/facade-contract.md, step A5): what was done, or why it could not be.
    func perform(_ action: JSONValue, in piece: PolkaActState) async -> PolkaDeed
}

extension PolkaAct {
    var asksCursor: Bool { false }
}

/// The place an action names: bars, or one of the musician's own phrases or parts.
@MainActor
struct PolkaAskedPlace {
    let ticks: Range<Double>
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

    /// As the app's line names it: «Тема, 1–8», «5–8».
    func words(in piece: PolkaActState) -> PolkaActPlace {
        PolkaActPlace(name: PlaceName.of(own, bars: bars, pickupBeat: piece.player.barBeats.pickupBeat, titled: true, piece.session.text),
                      spokenBars: piece.session.placeWords.spoken(bars.lowerBound, bars.upperBound))
    }

    /// Whether `selection` is this place.
    func isChosen(_ selection: ScoreSelection?, in piece: PolkaActState) -> Bool {
        guard let selection else { return false }
        if let own { return own.span == selection.onset..<selection.end }
        return selection.firstBar == bars.lowerBound && selection.lastBar == bars.upperBound
    }
}
