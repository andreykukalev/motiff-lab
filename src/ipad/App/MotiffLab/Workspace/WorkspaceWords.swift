import SwiftUI

// The old interface's words and colours for what Workspace's types name by a value (v2.0 stage 0,
// docs/v20-kept-layer.md): it goes with `UIText` and the old kit at the cutover.

extension ScoreController.Ink {
    var labelKey: String {
        switch self {
        case .graphite: "pencil.penGraphite"
        case .carmine: "pencil.penCarmine"
        case .forest: "pencil.penForest"
        case .ochre: "pencil.penOchre"
        }
    }

    var color: UIColor { DesignTokens.color("ink-\(rawValue)") }
}

extension SelectionNext {
    /// An item of «Дальше»'s menu: its words and where it goes; nil `target` where it cannot go (the piece's end).
    struct Item: Equatable {
        var words: String
        var target: Target?
    }

    /// `steps` in the old interface's words, with why they cannot go at the piece's end.
    static func items(selection: ScoreSelection, lastBar: Int?, phrases: PiecePhrases?, text: UIText) -> (items: [Item], why: String?) {
        let found = steps(selection: selection, lastBar: lastBar, phrases: phrases)
        return (found.steps.map { Item(words: words($0.move, text), target: $0.target) }, found.atEnd ? text["doors.atEnd"] : nil)
    }

    private static func words(_ move: Move, _ text: UIText) -> String {
        switch move {
        case .toPhrase(let number): text.format("doors.toPhrase", String(number))
        case .withPhrase(let number): text.format("doors.withPhrase", String(number))
        case .nextBars(let number): bars("doors.nextBar", "doors.nextBars", number, text)
        case .withBars(let number): bars("doors.withBar", "doors.withBars", number, text)
        }
    }

    /// One bar has its own words, with no number; any other count is counted. Russian's plural form «one» also stands for
    /// 21, 31…, so it carries the number («Следующий 21 такт») and is never the one-bar text (review of v1.15 doors).
    private static func bars(_ single: String, _ counted: String, _ number: Int, _ text: UIText) -> String {
        number == 1 ? text[single] : text.count(counted, number)
    }
}
