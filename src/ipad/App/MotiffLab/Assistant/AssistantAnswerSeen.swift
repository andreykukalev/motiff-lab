import Foundation

/// The bars of an answer in a draft, as the musician sees them: the model reads the place alone, its bars from the first one, and over the draft's
/// notes stand the piece's own numbers. Only what the app itself writes and plays by moves: the places, and the numerals of the words linked to one.
extension AssistantAnswer {
    /// How far the numbers of `context`, what a question sent, are from those over the notes (`question.seenFirst`); 0 outside a draft.
    static func shift(in context: JSONValue) -> Int {
        guard let seen = context["question"]?["seenFirst"]?.int, let first = context["bars"]?["from"]?.int else { return 0 }
        return seen - first
    }

    func seen(by shift: Int) -> AssistantAnswer {
        guard shift != 0 else { return self }
        var answer = self
        answer.lead = lead.map { $0.seen(by: shift) }
        answer.more = more.map { $0.seen(by: shift) }
        answer.actions = actions?.map { $0.seen(by: shift) }
        answer.parts = parts.map { part in
            var part = part
            part.blocks = part.blocks.map { $0.seen(by: shift) }
            part.actions = part.actions.map { $0.seen(by: shift) }
            return part
        }
        return answer
    }

    /// The bars' numerals of an address moved, not its beats: «2.3–4» by 8 is «10.3–12».
    static func seen(_ words: String, by shift: Int) -> String {
        let bar = #/(^|[^\d./])(\d+)(?![\d/])/#
        return words.replacing(bar) { found in "\(found.1)\((Int(found.2) ?? 0) + shift)" }
    }
}

private extension AssistantAnswer.Place {
    func seen(by shift: Int) -> Self {
        var place = self
        (place.from, place.to) = (from + shift, to + shift)
        return place
    }
}

private extension AssistantAnswer.Inline {
    func seen(by shift: Int) -> Self {
        guard let bars else { return self }
        var inline = self
        inline.bars = bars.seen(by: shift)
        inline.text = AssistantAnswer.seen(text, by: shift)
        return inline
    }
}

private extension AssistantAnswer.Block {
    func seen(by shift: Int) -> Self {
        switch self {
        case let .text(inlines): .text(inlines.map { $0.seen(by: shift) })
        case let .table(table):
            .table(AssistantAnswer.Table(columns: table.columns, rows: table.rows.map { row in row.map { cell in cell.map { $0.seen(by: shift) } } }))
        case let .rows(rows, chords): .rows(rows.map { AssistantAnswer.Row(bars: $0.bars.seen(by: shift), text: $0.text) }, chords: chords)
        case let .places(places): .places(places.map { $0.seen(by: shift) })
        }
    }
}

private extension AssistantAnswer.Action {
    func seen(by shift: Int) -> Self {
        switch self {
        case let .play(label, bars): .play(label: AssistantAnswer.seen(label, by: shift), bars: bars.seen(by: shift))
        case let .compare(label, bars, draft): .compare(label: AssistantAnswer.seen(label, by: shift), bars: bars.seen(by: shift), draft: draft)
        case let .playAll(label, places): .playAll(label: AssistantAnswer.seen(label, by: shift), places: places.map { $0.seen(by: shift) })
        case .ask: self
        }
    }
}
