import SwiftUI
import XCTest

@testable import MotiffLab

/// The links in an answer of the assistant (the Assistant links, option А, 2026-12-09): what a cited fact opens, the terms,
/// the questions to ask next and the actions under it, the ways on from a link's card, a place's bars in time, and the
/// words dictation expects.
@MainActor
final class AnswerLinksTests: XCTestCase {
    private let context = JSONValue.parse(#"""
    {"digest": {"items": [
       {"id": "chord.1.1", "kind": "chord", "text": "Am, такт 1, доля 1", "shows": "Am", "bars": {"from": 1, "to": 1},
        "chord": {"step": 5, "alter": 0, "type": "minor", "key": {"fifths": 0, "mode": "minor"}, "numeral": "i", "function": "tonic", "functionName": "тоника"}},
       {"id": "key.1", "kind": "key", "text": "ля минор, такты 1–16", "shows": "ля минор", "bars": {"from": 1, "to": 16}, "key": {"fifths": 0, "mode": "minor"}},
       {"id": "phrase.2", "kind": "phrase", "text": "Фраза 2, такты 5–8", "shows": "фраза 2", "bars": {"from": 5, "to": 8}},
       {"id": "summary", "kind": "summary", "text": "Пьеса в двух частях"}],
     "ids": ["chord.1.1", "key.1", "phrase.2", "summary"]},
     "terms": [{"id": "circleOfFifths", "name": "квинтовый круг", "line": "Тональности по кругу.", "opens": "keys"},
               {"id": "albertiBass", "name": "альбертиевы басы", "line": "Фигура левой руки.", "opens": "explorer", "target": "alberti"}]}
    """#)!

    func testACitedChordKeyOrPlaceIsALinkShownByItsOwnWordsAndAFactToldInASentenceIsNot() {
        let pieces = AssistantChat.pieces(of: "Начало на [[chord.1.1]] в [[key.1]], потом [[phrase.2]]. [[summary]]", context: context, results: [])

        XCTAssertEqual(pieces.map(\.shown), ["Начало на ", "Am", " в ", "ля минор", ", потом ", "фраза 2", ". ", "Пьеса в двух частях"])
        XCTAssertEqual(pieces.map { $0.link?.kind }, [nil, .chord, nil, .key, nil, .place, nil, nil])
        XCTAssertEqual(pieces[1].link?.chord, AnswerLink.Chord(step: 5, alter: 0, type: "minor", numeral: "i", functionName: "тоника", key: AnswerLink.Key(fifths: 0, minor: true)))
        XCTAssertEqual(pieces[1].link?.chord?.role, "i · тоника")
        XCTAssertEqual(pieces[5].bars, 5...8)
        XCTAssertEqual(pieces[7].cites, "summary")
    }

    func testAnAnswerThatNamesWhatItCitesDoesNotSayItTwice() {
        let pieces = AssistantChat.pieces(of: "Это аккорд Am [[chord.1.1]], а не Gm.", context: context, results: [])
        XCTAssertEqual(pieces.map(\.shown), ["Это аккорд ", "Am", ", а не Gm."])
        XCTAssertNil(AnswerLink.saying("Am", before: "аккорд CAm "), "only a word of its own")
        XCTAssertEqual(AnswerLink.saying("ля минор", before: "в Ля минор "), "в ")
    }

    func testATermIsLinkedToTheLineTheContextListsAndIsPlainWordsOtherwise() {
        let pieces = AssistantChat.pieces(of: "Соседи на [[term.circleOfFifths|квинтовом круге]], [[term.cadence|каденция]].", context: context, results: [])
        XCTAssertEqual(pieces.map(\.shown), ["Соседи на ", "квинтовом круге", ", ", "каденция", "."])
        XCTAssertEqual(pieces[1].link, AnswerLink(kind: .term, title: "квинтовом круге", heading: "квинтовый круг", line: "Тональности по кругу.", opens: "keys"))
        XCTAssertNil(pieces[3].link, "a term the context does not list")
    }

    func testTheReplyCarriesTheQuestionsToAskNextAndTheActionsAnOlderOneDoesNot() {
        let reply = AssistantReply(JSONValue.parse(#"""
        {"kind": "answer", "text": "На [[chord.1.1]].", "fallback": false, "asks": ["Почему?"],
         "actions": [{"kind": "listen", "label": "Послушать Am", "bars": {"from": 1, "to": 1}},
                     {"kind": "circle", "label": "Квинтовый круг: ля минор", "key": {"fifths": 0, "mode": "minor"}},
                     {"kind": "map", "label": "Открыть карту пьесы"}, {"kind": "dance", "label": "?"}]}
        """#)!)
        guard case let .answer(_, _, _, extras)? = reply else { return XCTFail("an answer") }
        XCTAssertEqual(extras.asks, ["Почему?"])
        XCTAssertEqual(extras.actions.map(\.action), [.listen(1...1), .reference(.key(fifths: 0, minor: true)), .map], "a kind this iPad does not know is left out")
        XCTAssertEqual(AssistantReply(JSONValue.parse(#"{"kind": "answer", "text": "x", "fallback": false}"#)!), .answer(text: "x", fallback: false))
    }

    func testAnExchangeKeptBeforeTheLinksIsReadAsItWas() throws {
        let kept = #"{"id": "e1", "question": "Q", "scope": "S", "answer": [{"text": "A minor", "cites": "key"}], "fallback": false, "added": false}"#
        let exchange = try JSONDecoder().decode(AssistantExchange.self, from: Data(kept.utf8))
        XCTAssertNil(exchange.answer[0].link)
        XCTAssertNil(exchange.asks)
        XCTAssertNil(exchange.actions)
    }

    func testOnlyALinkIsAnAddressAndBlue() {
        let pieces = AssistantChat.pieces(of: "На [[chord.1.1]]. [[summary]]", context: context, results: [])
        let text = AnswerText.attributed(pieces, opened: 1)
        let links = text.runs.compactMap(\.link)
        XCTAssertEqual(links, [URL(string: "motiff-answer:1")!])
        XCTAssertEqual(AnswerText.index(of: links[0]), 1)
        XCTAssertNil(AnswerText.index(of: URL(string: "https://example.com")!))
    }

    func testALinksCardOffersOnlyTheWaysOnItsKindHas() {
        let ru = UIText(language: "ru")
        let pieces = AssistantChat.pieces(of: "[[chord.1.1]] [[key.1]] [[phrase.2]] [[term.albertiBass|альбертиевы басы]]", context: context, results: [])
        func ways(_ index: Int) -> [AnswerAction] {
            AnswerLinkCard(link: pieces[index].link!, bars: pieces[index].bars, text: ru, act: { _ in }, close: {}).ways.map(\.action)
        }
        XCTAssertEqual(ways(0), [.select(1...1), .listen(1...1), .reference(.chord(step: 5, alter: 0, type: "minor"))])
        XCTAssertEqual(ways(2), [.reference(.key(fifths: 0, minor: true))])
        XCTAssertEqual(ways(4), [.select(5...8), .listen(5...8)])
        XCTAssertEqual(ways(6), [.reference(.explorer("alberti"))])
        XCTAssertEqual(AnswerLinkCard(link: pieces[4].link!, bars: 5...8, text: ru, act: { _ in }, close: {}).ways.first?.label, "Выделить такты 5–8")
    }

    func testAPlacesBarsAreTheirStretchOfTime() {
        let beats = BarBeats(marks: [0, 1, 2].flatMap { bar in [1, 2, 3].map { BarBeats.Mark(at: Double(bar * 1440 + ($0 - 1) * 480), place: BarBeat(bar: bar + 1, beat: $0)) } })
        XCTAssertEqual(beats.span(bars: 2...2), 1440..<2880)
        XCTAssertEqual(beats.span(bars: 2...3), 1440..<4320, "the last bar ends a beat after its last beat")
        XCTAssertNil(beats.span(bars: 7...8))
    }

    func testDictationExpectsTheMusicWordsOfItsLanguage() {
        XCTAssertTrue(DictationFlow.musicWords(language: "ru").contains("квинтовый круг"))
        XCTAssertTrue(DictationFlow.musicWords(language: "en").contains("circle of fifths"))
    }
}
