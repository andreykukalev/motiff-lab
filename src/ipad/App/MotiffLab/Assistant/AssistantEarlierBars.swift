import Foundation

extension AssistantChat {
    /// The conversation, kept before 1.28, by the paper's numbers, once: the places its answers show and play stay on their
    /// music. A draft not accepted names its bars in its call, so it is cancelled and one only compared goes; the model is
    /// told nothing of then, whose words have the numbers of then. The musician's conversation stays whole.
    mutating func renumber(by earlier: EarlierBars) {
        guard printedBars == nil else { return }
        printedBars = true
        guard !earlier.bars.isEmpty else { return }
        history = []
        for index in exchanges.indices {
            exchanges[index].reply?.renumber(by: earlier)
            exchanges[index].compared = nil
            for draft in exchanges[index].drafts ?? [] where draft.state == .proposed { exchanges[index].mark(draft.id, .cancelled) }
        }
    }
}

extension EarlierBars {
    /// The same music by the printed numbers: a place that was a part of a bar names its beats.
    func printed(_ place: AssistantAnswer.Place) -> AssistantAnswer.Place {
        guard let from = part(place.from), let to = part(place.to) else { return place }
        var beats = place.beats ?? AssistantAnswer.Place.Beats()
        if place.from == place.to {
            // In one bar a beat alone is that beat (`AssistantAnswer.Place.address`): both are said before either moves.
            if let only = beats.from, beats.to == nil { beats.to = only }
            if beats.to != nil, beats.from == nil { beats.from = 1 }
        }
        beats.from = beats.from.map { $0 + from.from - 1 } ?? (from.from > 1 ? from.from : nil)
        beats.to = beats.to.map { $0 + to.from - 1 } ?? (isLast(place.to) ? nil : to.to)
        if from.bar == to.bar {
            if beats.from != nil, beats.to == nil { beats.to = to.to }
            if beats.to != nil, beats.from == nil { beats.from = 1 }
        }
        let named = beats.from != nil || beats.to != nil
        return AssistantAnswer.Place(from: from.bar, to: to.bar, beats: named ? beats : nil)
    }
}

private extension AssistantAnswer {
    mutating func renumber(by earlier: EarlierBars) {
        lead = lead.map { $0.renumbered(by: earlier) }
        more = more.map { $0.renumbered(by: earlier) }
        for index in parts.indices {
            parts[index].blocks = parts[index].blocks.map { $0.renumbered(by: earlier) }
            parts[index].actions = parts[index].actions.map { action in
                switch action {
                case let .play(label, bars):
                    let printed = earlier.printed(bars)
                    return .play(label: bars.words(label, by: printed), bars: printed)
                case let .compare(label, bars, draft):
                    let printed = earlier.printed(bars)
                    return .compare(label: bars.words(label, by: printed), bars: printed, draft: draft)
                case .playAll, .ask:
                    // The app's own answers came after 1.28.
                    return action
                }
            }
        }
    }
}

private extension AssistantAnswer.Block {
    func renumbered(by earlier: EarlierBars) -> Self {
        switch self {
        case let .text(inlines):
            return .text(inlines.map { $0.renumbered(by: earlier) })
        case let .table(table):
            let rows = table.rows.map { row in row.map { cell in cell.map { $0.renumbered(by: earlier) } } }
            return .table(AssistantAnswer.Table(columns: table.columns, rows: rows))
        case .rows, .places:
            return self
        }
    }
}

private extension AssistantAnswer.Inline {
    func renumbered(by earlier: EarlierBars) -> Self {
        guard let bars else { return self }
        let printed = earlier.printed(bars)
        return AssistantAnswer.Inline(text: bars.words(text, by: printed), fact: fact, term: term, bars: printed)
    }
}

private extension AssistantAnswer.Place {
    /// `text` with this place's bar numbers as `printed` has them; a beat after a bar's number («4.2») goes with it.
    func words(_ text: String, by printed: AssistantAnswer.Place) -> String {
        guard printed != self else { return text }
        var words = ""
        var rest = Substring(text)
        while let digit = rest.firstIndex(where: \.isWholeNumber) {
            words += rest[..<digit]
            let number = rest[digit...].prefix(while: \.isWholeNumber)
            rest = rest[number.endIndex...]
            let ends: [(old: Int, bar: Int, beat: Int?, new: Int?)] = [
                (from, printed.from, beats?.from, printed.beats?.from), (to, printed.to, beats?.to, printed.beats?.to),
            ]
            guard let end = ends.first(where: { String($0.old) == number }) else {
                words += number
                continue
            }
            words += String(end.bar)
            if let beat = end.beat, let new = end.new, rest.hasPrefix(".\(beat)") {
                words += ".\(new)"
                rest = rest.dropFirst(".\(beat)".count)
            }
        }
        return words + rest
    }
}
