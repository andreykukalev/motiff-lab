import XCTest

@testable import MotiffLab

/// The marks put at a place by the musician's words (ADR 0045, section 5): a label, a bookmark and a phrase's boundary, each told in the
/// app's words and taken back.
@MainActor
final class PolkaMarkActsTests: PolkaActsTestCase {
    func testALabelIsPutOnThePlaceNamedAndTakenBack() async throws {
        let (session, units) = try await open()
        let span = PhrasePlace(unit: units[1]).span
        try await ask(session, "mark.label", #"{"place": \#(phrase(2)), "name": "сексты"}"#, words: "Поставь метку «сексты» на фразу 2")
        XCTAssertEqual(session.labels.places.names(at: span), ["сексты"])
        XCTAssertNil(chosen(session), "the chosen place stays as it was")
        // The model reads the labels as they are now, from the context music-core writes (ADR 0045, section 2).
        let context = await AssistantAsker.context(piece: session.piece.id, asked: [:], place: nil)
        let call = try XCTUnwrap(AssistantActCall(XCTUnwrap(JSONValue.parse(#"{"tool": "mark.label", "kind": "mark", "ok": true, "action": {}}"#))))
        let part = try XCTUnwrap(call.result(done: true, context: context, language: "ru")["labels"])
        XCTAssertEqual(part["items"]?.items.count, 1)
        XCTAssertTrue(part.text.contains("сексты"))
        _ = session.tools.acts.told(for: "q1")
        await session.tools.acts.takeBack("q1")
        XCTAssertEqual(session.tools.acts.backs["q1"], .done)
        XCTAssertEqual(session.labels.places.names(at: span), [])
    }

    /// #1467: the shelf's flag by words, under the name the musician gave it; taken back, the bookmarks before it stay.
    func testABookmarkIsPutInByWordsAndTakenBack() async throws {
        let (session, units) = try await open()
        let kept = session.phrases.bookmarks.kept
        await kept.load(piece: session.piece.id)
        await kept.add(0..<PhrasePlace(unit: units[0]).span.upperBound)
        let before = kept.shelf?.bookmarks
        let span = PhrasePlace(unit: units[1]).span
        try await ask(session, "mark.bookmark", #"{"place": \#(phrase(2)), "name": "трудно"}"#, words: "Добавь фразу 2 в закладки, назови «трудно»")
        XCTAssertEqual(kept.shelf?.bookmarks(over: span).map(\.title), ["трудно"])
        XCTAssertNil(chosen(session), "the chosen place stays as it was")
        let bar = units[2].lastBar + 3
        try await ask(session, "mark.boundary", #"{"bar": \#(bar), "beat": null, "side": "before"}"#, words: "Поставь границу фразы перед тактом \(bar)")
        XCTAssertTrue(try XCTUnwrap(session.tools.acts.told(for: "q1")?.shown).hasPrefix("Закладка «трудно»: "))
        await session.tools.acts.takeBack("q1")
        XCTAssertEqual(session.tools.acts.backs["q1"], .done)
        XCTAssertEqual(kept.shelf?.bookmarks, before)
        XCTAssertEqual(session.score.selectionModel.phrases?.units.count, 3)
    }

    /// What the musician took out with the flag stays the one «Вернуть» and the flag bring back; the question's own do not come back.
    func testTwoBookmarksTakenBackLeaveTheFlagsOwnWayBack() async throws {
        let (session, units) = try await open()
        let kept = session.phrases.bookmarks.kept
        await kept.load(piece: session.piece.id)
        let spans = units.map { PhrasePlace(unit: $0).span }
        for number in 1...2 { try await ask(session, "mark.bookmark", #"{"place": \#(phrase(number)), "name": null}"#, words: "Фразы 1 и 2 в закладки") }
        XCTAssertEqual(kept.shelf?.bookmarks.map(\.ticks), Array(spans.prefix(2)))
        _ = session.tools.acts.told(for: "q1")
        await session.tools.acts.takeBack("q1")
        XCTAssertEqual(session.tools.acts.backs["q1"], .done)
        XCTAssertEqual(kept.shelf?.bookmarks, [])
        XCTAssertNil(kept.takenFrom, "the flag puts a new one, not these")
    }

    func testABoundaryIsSetWhereItWasNamedAndTakenBack() async throws {
        let (session, units) = try await open()
        let model = session.score.selectionModel
        let before = model.phrases?.state.spans
        let bar = units[2].lastBar + 3
        try await ask(session, "mark.boundary", #"{"bar": \#(bar), "beat": null, "side": "before"}"#, words: "Поставь границу фразы перед тактом \(bar)")
        XCTAssertEqual(model.phrases?.units.count, 4)
        let context = await AssistantAsker.context(piece: session.piece.id, asked: [:], place: nil)
        let call = try XCTUnwrap(AssistantActCall(XCTUnwrap(JSONValue.parse(#"{"tool": "mark.boundary", "kind": "mark", "ok": true, "action": {}}"#))))
        XCTAssertEqual(call.result(done: true, context: context, language: "ru")["phrases"]?["items"]?.items.count, 4)
        XCTAssertEqual(session.tools.acts.told(for: "q1")?.shown, "Граница фразы: \(bar).")
        XCTAssertEqual(session.tools.acts.told(for: "q1")?.spoken, "Граница фразы: такт \(bar).")
        await session.tools.acts.takeBack("q1")
        XCTAssertEqual(session.tools.acts.backs["q1"], .done)
        XCTAssertEqual(model.phrases?.state.spans, before)
    }
}
