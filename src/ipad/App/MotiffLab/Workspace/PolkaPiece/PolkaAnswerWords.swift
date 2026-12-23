import SwiftUI

/// The words of an answer as its paragraphs show and say them (kit rules, «Ассистент в полную силу»; canvas B-24): the
/// app's facts in its colour with dotted underlining, places underlined, and what a touch of each does. On the screen the
/// bars are numerals as music-core wrote them; VoiceOver hears them in words, from the place's own numbers. Pure.
struct PolkaAnswerWords {
    let answer: AssistantAnswer
    let text: UIText

    /// What a touch of a link does.
    enum Touch: Equatable {
        /// Its bars are shown in the notes.
        case show(ClosedRange<Int>)
        /// The app's own line about it shows under the paragraph: a term's, or a fact's with no bars.
        case line(String)
    }

    private static let scheme = "motiff-answer"

    func touch(_ inline: AssistantAnswer.Inline) -> Touch? {
        if let bars = inline.bars?.range { return .show(bars) }
        if inline.term != nil { return answer.link(of: inline)?.line.map(Touch.line) }
        guard let id = inline.fact, let fact = answer.facts.first(where: { $0["id"]?.string == id }) else { return nil }
        return fact["bars"]?.bars.map(Touch.show) ?? fact["text"]?.string.map(Touch.line)
    }

    /// The words in `style` with their links, each addressed by its place among `inlines` (`index(of:)`).
    func shown(_ inlines: [AssistantAnswer.Inline], in style: PolkaTextStyle) -> AttributedString {
        var words = AttributedString()
        for (index, inline) in inlines.enumerated() {
            var part = AttributedString(inline.text)
            if touch(inline) != nil {
                part.link = URL(string: "\(Self.scheme):\(index)")
                part.foregroundColor = inline.fact == nil ? PolkaColor.ink : PolkaColor.app
                part.underlineStyle = Text.LineStyle(pattern: inline.bars == nil ? .dot : .solid)
                if inline.fact != nil { part.font = style.strong.font }
            }
            words += part
        }
        return words
    }

    static func index(of url: URL) -> Int? {
        guard url.scheme == scheme else { return nil }
        return Int(url.absoluteString.dropFirst(scheme.count + 1))
    }

    /// The same words for VoiceOver.
    func spoken(_ inlines: [AssistantAnswer.Inline]) -> String {
        inlines.map { inline in inline.bars.map { Self.spoken($0, text) } ?? inline.text }.joined()
    }

    /// A place in words: «такты 2–4», «такт 6, доля 2», «такт 6, доля 2, по такт 8»; from a pickup, «с затакта по такт 1»,
    /// whatever beat it starts on (`barsText`).
    static func spoken(_ place: AssistantAnswer.Place, _ text: UIText) -> String {
        let whole = barsText(place.from, place.to, text)
        guard let beats = place.beats, beats.from != nil || beats.to != nil else { return whole }
        func end(_ bar: Int, _ beat: Int?) -> String {
            beat.map { BarBeat(bar: bar, beat: $0).words(text) } ?? barsText(bar, bar, text)
        }
        let first = end(place.from, beats.from)
        if place.from == place.to, beats.to == nil || beats.to == beats.from { return first }
        if place.from == 0, beats.to == nil { return whole }
        return text.format("polkaPiece.assistant.place.spoken", first, end(place.to, beats.to))
    }

    /// What VoiceOver is told once the answer has come at once: its point, and that it broke off when its `note` says so.
    func announced(note: String?) -> String {
        let point = answer.said == .offSubject ? text["polkaPiece.assistant.offSubject"] : spoken(answer.lead)
        return ([point] + (note.map { [text[AssistantBrokenOff.line($0)]] } ?? [])).joined(separator: " ")
    }
}
