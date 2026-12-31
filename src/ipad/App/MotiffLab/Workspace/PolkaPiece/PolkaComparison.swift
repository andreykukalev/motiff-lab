import Foundation

/// Two places of one piece as music-core compared them (`places.compare`), with the piece's notes to hear them by: what the page shows of
/// them and what each button of theirs plays.
struct PolkaComparison {
    /// What is heard: one difference, all of them in turn, or both places whole.
    enum Heard: Equatable {
        case difference(Int)
        case differences
        case both
    }

    /// A stretch of one place that sounds, for the difference it is of.
    struct Step {
        let side: Int
        let difference: Int?
        let pass: PolkaHeardAlone<Heard>.Pass
    }

    let places: [PolkaPlaceBeside]
    let answer: PlacesCompareAnswer
    /// The piece's notes for either place, in the key it is shown in.
    let notes: [[PlaybackNote]]

    /// Both versions of a difference from the bar before it, the first place's first; what has no notes is passed over.
    func steps(of heard: Heard) -> [Step] {
        switch heard {
        case .difference(let index): return answer.differences.indices.contains(index) ? steps(index) : []
        case .differences: return answer.differences.indices.flatMap(steps)
        case .both: return places.indices.compactMap { step($0, places[$0].ticks) }
        }
    }

    private func steps(_ difference: Int) -> [Step] {
        answer.differences[difference].sides.enumerated().compactMap { side, part in part.hear.flatMap { step(side, $0.ticks, of: difference) } }
    }

    private func step(_ side: Int, _ ticks: Range<Double>, of difference: Int? = nil) -> Step? {
        let pass = PolkaHeardAlone<Heard>.Pass(ticks, of: notes[side])
        return pass.notes.isEmpty ? nil : Step(side: side, difference: difference, pass: pass)
    }

    /// The main button's: «Сыграть отличия» where some are marked, else «Сыграть обе подряд».
    var main: Heard { answer.differences.isEmpty ? .both : .differences }

    /// What the main button says.
    var mainTitle: String {
        if main == .differences { return "polkaPiece.compare.play" }
        return places.allSatisfy { $0.own != nil } ? "polkaPiece.compare.playBoth" : "polkaPiece.compare.playBoth.places"
    }

    /// Where a difference is in each place; nil in the one that has nothing there.
    func bars(of difference: Int) -> [BarSpan?] {
        let pairs = answer.bars[answer.differences[difference].from...answer.differences[difference].to]
        return [pairs.compactMap(\.first), pairs.compactMap(\.second)].map { bars in bars.first.map { BarSpan($0, bars[bars.count - 1]) } }
    }

    /// What the page shows; `notes` is the comparison's document engraved, `size` how much larger than usual the words are read.
    func shown(_ notes: String, beats: BarBeats, size: Double, _ text: UIText) -> CompareShown {
        let number = { (bar: Int?) in bar.map { BarSpan($0, $0).text } ?? "" }
        return CompareShown(
            notes: notes,
            compared: answer.are == .same || answer.are == .differing,
            rows: places.map { place in
                let spoken = place.spoken(text)
                return .init(number: place.own?.number ?? "", name: place.own?.name ?? "", address: place.address?.text ?? "", spoken: spoken,
                             play: text.format("polkaPiece.compare.listen", spoken), pause: text["polkaPiece.pause"])
            },
            bars: answer.bars.map { .init(first: number($0.first), second: number($0.second)) },
            differences: answer.differences.enumerated().map { index, difference in
                let bars = self.bars(of: index).compactMap { $0?.words(text) }.joined(separator: ", ")
                return .init(from: difference.from, to: difference.to, lines: difference.lines,
                             spoken: text.format("polkaPiece.compare.difference", bars, difference.spoken), notes: difference.sides.flatMap(\.notes))
            },
            folds: answer.folds.map { fold in
                let bars = answer.bars[fold.from...fold.to]
                let first = beats.address(of: fold.first.ticks) ?? BarSpan(bars.first?.first ?? 0, bars.last?.first ?? 0)
                let second = beats.address(of: fold.second.ticks) ?? BarSpan(bars.first?.second ?? 0, bars.last?.second ?? 0)
                return .init(from: fold.from, to: fold.to, first: first.text, second: second.text, word: text["polkaPiece.compare.fold"],
                             spoken: text.format("polkaPiece.compare.fold.spoken", first.words(text), second.words(text)))
            },
            text: size
        )
    }
}
