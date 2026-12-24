import SwiftUI
import XCTest

@testable import MotiffLab

/// The links in an answer of the assistant (the Assistant links, option А, 2026-12-09): what a fact and a term open, the
/// Reference a term's card opens, a place's bars in time, and the words dictation expects.
@MainActor
final class AnswerLinksTests: XCTestCase {
    private func link(_ item: String) -> AnswerLink? { JSONValue.parse(item).flatMap { AnswerLink($0) } }

    func off_testAFactOpensItsChordItsKeyOrItsPlaceAndOneToldInASentenceNothing() {
        let chord = link(#"""
        {"id": "chord.1.1", "kind": "chord", "text": "Am, такт 1, доля 1", "shows": "Am", "bars": {"from": 1, "to": 1},
         "chord": {"step": 5, "alter": 0, "type": "minor", "key": {"fifths": 0, "mode": "minor"}, "numeral": "i", "function": "tonic", "functionName": "тоника"}}
        """#)
        XCTAssertEqual(chord?.kind, .chord)
        XCTAssertEqual(chord?.chord, AnswerLink.Chord(step: 5, alter: 0, type: "minor", numeral: "i", functionName: "тоника", key: AnswerLink.Key(fifths: 0, minor: true)))
        XCTAssertEqual(chord?.chord?.role, "i · тоника")
        let key = link(#"{"id": "key.1", "kind": "key", "text": "ля минор, такты 1–16", "shows": "ля минор", "key": {"fifths": 0, "mode": "minor"}}"#)
        XCTAssertEqual(key?.kind, .key)
        XCTAssertEqual(key?.title, "ля минор")
        XCTAssertEqual(link(#"{"id": "phrase.2", "kind": "phrase", "text": "Фраза 2, такты 5–8", "bars": {"from": 5, "to": 8}}"#)?.kind, .place)
        XCTAssertNil(link(#"{"id": "summary", "kind": "summary", "text": "Пьеса в двух частях"}"#))
    }

    func off_testATermOpensItsLineUnderTheAnswersWords() {
        let term = JSONValue.parse(#"{"id": "circleOfFifths", "name": "квинтовый круг", "line": "Тональности по кругу.", "opens": "keys"}"#)!
        XCTAssertEqual(
            AnswerLink(term: term, said: "квинтовом круге"),
            AnswerLink(kind: .term, title: "квинтовом круге", heading: "квинтовый круг", line: "Тональности по кругу.", opens: "keys")
        )
    }

    /// A term's «В Справочнике» opens «Аккорды и гаммы» on the scale or the chord it names, not the other one.
    func off_testTheReferenceOpensOnTheScaleOrTheChordALinkNames() async {
        let reference = ReferenceController()
        await reference.open(.scale("harmonicMinor"), language: "en", naming: "letters")
        XCTAssertEqual(reference.mode, "chords")
        XCTAssertTrue(reference.sounding.scale)
        XCTAssertEqual(reference.scales?.scale?.form, "harmonicMinor")

        await reference.open(.chordType("dominant7"), language: "en", naming: "letters")
        XCTAssertFalse(reference.sounding.scale)
        XCTAssertEqual(reference.chords?.chord?.type, "dominant7")
    }

    func off_testAPlacesBarsAreTheirStretchOfTime() {
        let beats = BarBeats(marks: [0, 1, 2].flatMap { bar in [1, 2, 3].map { BarBeats.Mark(at: Double(bar * 1440 + ($0 - 1) * 480), place: BarBeat(bar: bar + 1, beat: $0)) } })
        XCTAssertEqual(beats.span(bars: 2...2), 1440..<2880)
        XCTAssertEqual(beats.span(bars: 2...3), 1440..<4320, "the last bar ends a beat after its last beat")
        XCTAssertNil(beats.span(bars: 7...8))
    }

    func off_testDictationExpectsTheMusicWordsOfItsLanguage() {
        XCTAssertTrue(DictationFlow.musicWords(language: "ru").contains("квинтовый круг"))
        XCTAssertTrue(DictationFlow.musicWords(language: "en").contains("circle of fifths"))
    }
}
