import XCTest

@testable import MotiffLab

/// The assistant's panel over the piece (kit rules, «Ассистент в полную силу»; canvas B-24): the words of every answer of
/// the contract with what a touch of each does, what an answer's Play sounds, and the room its field leaves the keyboard.
@MainActor
final class PolkaAssistantTests: XCTestCase {
    private let russian = UIText.of("ru")

    /// The answers of tests/contracts/assistant-answers.json, one for each board, by their id.
    private func answers() throws -> [String: AssistantAnswer] {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("contracts/assistant-answers.json")
        let cases = try XCTUnwrap(JSONValue.parse(Data(contentsOf: file)))["cases"]?.items ?? []
        return try Dictionary(uniqueKeysWithValues: cases.map { one -> (String, AssistantAnswer) in
            guard case let .answer(_, answer)? = try AssistantReply(XCTUnwrap(one["reply"])) else { throw CocoaError(.coderReadCorrupt) }
            return (try XCTUnwrap(one["id"]?.string), answer)
        })
    }

    /// Every text of an answer: its point, what stands under it, its parts' paragraphs and its tables' cells.
    private func texts(_ answer: AssistantAnswer) -> [[AssistantAnswer.Inline]] {
        [answer.lead] + answer.parts.flatMap(\.blocks).flatMap { block -> [[AssistantAnswer.Inline]] in
            switch block {
            case let .text(inlines): [inlines]
            case let .table(table): table.rows.flatMap { $0 }
            }
        }
    }

    // MARK: - Words

    func testEveryAnswersLinksDoSomething() throws {
        let answers = try self.answers()
        XCTAssertGreaterThanOrEqual(answers.count, 8)
        for (id, answer) in answers {
            let words = PolkaAnswerWords(answer: answer, text: russian)
            for inlines in texts(answer) {
                let shown = words.shown(inlines, in: PolkaType.body)
                XCTAssertEqual(String(shown.characters), inlines.map(\.text).joined(), "\(id): the words as they came")
                let linked = shown.runs.compactMap { $0.link }.compactMap(PolkaAnswerWords.index)
                let named = inlines.indices.filter { inlines[$0].fact != nil || inlines[$0].term != nil || inlines[$0].bars != nil }
                XCTAssertEqual(linked, named, "\(id): each fact, term and place is a link, and nothing else")
            }
        }
    }

    func testATouchShowsThePlaceOrTheAppsLine() throws {
        let answers = try self.answers()
        func touch(_ id: String, _ text: String) throws -> PolkaAnswerWords.Touch? {
            let answer = try XCTUnwrap(answers[id])
            let inline = try XCTUnwrap(texts(answer).joined().first { $0.text == text }, text)
            return PolkaAnswerWords(answer: answer, text: russian).touch(inline)
        }
        XCTAssertEqual(try touch("whatIsThis", "2–4"), .show(2...4))
        XCTAssertEqual(try touch("whatIsThis", "0.3–1"), .show(0...1))
        XCTAssertEqual(try touch("whatIsThis", "E"), .show(3...3), "the bars of the app's fact")
        XCTAssertEqual(try touch("twoSources", "ещё два раза"), .line("Мотив звучит ещё 2 раза, всегда на той же высоте."), "a fact of no one place")
        XCTAssertEqual(try touch("twoSources", "форма"), .line("Из каких частей сложена пьеса и как они сменяют друг друга."))
        XCTAssertNil(try touch("twoSources", "Да, "))
        let words = PolkaAnswerWords(answer: try XCTUnwrap(answers["oneParagraph"]), text: russian)
        XCTAssertNil(words.touch(AssistantAnswer.Inline(text: "Am", fact: "chord.99.1")), "a fact the answer does not carry")
        XCTAssertNil(PolkaAnswerWords.index(of: URL(string: "https://example.test/1")!))
    }

    /// VoiceOver hears a place in words, never its numerals («6.2» would be a fraction).
    func testPlacesAreSpokenInWords() throws {
        func spoken(_ from: Int, _ to: Int, _ beats: (from: Int?, to: Int?)? = nil) -> String {
            var fields: [String: JSONValue] = ["from": .int(from), "to": .int(to)]
            if let beats { fields["beats"] = .object(["from": beats.from, "to": beats.to].compactMapValues { $0.map(JSONValue.int) }) }
            let place = try? JSONDecoder().decode(AssistantAnswer.Place.self, from: JSONValue.object(fields).data)
            return place.map { PolkaAnswerWords.spoken($0, russian) } ?? ""
        }
        XCTAssertEqual(spoken(2, 4), "такты 2–4")
        XCTAssertEqual(spoken(8, 8), "такт 8")
        XCTAssertEqual(spoken(6, 6, (2, nil)), "такт 6, доля 2")
        XCTAssertEqual(spoken(6, 8, (2, nil)), "такт 6, доля 2, по такт 8")
        XCTAssertEqual(spoken(6, 8, (2, 1)), "такт 6, доля 2, по такт 8, доля 1")
        XCTAssertEqual(spoken(0, 1, (3, nil)), "с затакта по такт 1")
        XCTAssertEqual(spoken(0, 0, (3, nil)), "затакт, доля 3")

        let answers = try self.answers()
        let undetermined = PolkaAnswerWords(answer: try XCTUnwrap(answers["undetermined"]), text: russian)
        XCTAssertEqual(undetermined.announced, "Слышится ля минор, но в самих нотах он не дописан: в такт 8 нет терции.")
        let offSubject = PolkaAnswerWords(answer: try XCTUnwrap(answers["offSubject"]), text: russian)
        XCTAssertEqual(offSubject.announced, "Я здесь только для музыки и этой пьесы.")
    }

    // MARK: - An answer's Play

    private func note(_ onset: Double, _ pitch: Int = 60) -> PlaybackNote {
        PlaybackNote(onset: onset, duration: 240, pitch: pitch, velocity: 64)
    }

    /// Lets the tasks started by a press or by the player's change run.
    private func settle(until done: () -> Bool) async {
        for _ in 0..<1000 where !done() { await Task.yield() }
    }

    func testAPlaySoundsItsBarsAndStopsWhenPressedAgain() async {
        let player = Player()
        let heard = PolkaHeardAlone<String>(player: player)
        heard.wire()
        heard.press("e1.0", over: 0..<960) { [self] in [[note(0), note(1920)]] }
        await settle { heard.sounding != nil }
        XCTAssertEqual(heard.sounding, "e1.0")
        XCTAssertTrue(player.hearingAlone)
        heard.press("e1.0", over: 0..<960) { XCTFail("not read again"); return [] }
        await settle { heard.sounding == nil }
        XCTAssertNil(heard.sounding)
        XCTAssertFalse(player.hearingAlone)
    }

    /// «Сыграть оба варианта»: the notes as written, then with the draft; another Play pressed meanwhile takes over.
    func testAComparisonSoundsItsTwoPassesOneAfterAnother() async {
        let player = Player()
        let heard = PolkaHeardAlone<String>(player: player)
        heard.wire()
        heard.press("both", over: 0..<960) { [self] in [[note(0, 64)], [note(0, 62)]] }
        await settle { heard.sounding != nil }
        player.setLoop(nil) // The first pass ended, as the player says it at the loop's end.
        await settle { player.hearingAlone }
        XCTAssertTrue(player.hearingAlone, "the second follows")
        XCTAssertEqual(heard.sounding, "both")
        player.setLoop(nil)
        await settle { heard.sounding == nil }
        XCTAssertNil(heard.sounding, "and no third")
    }

    func testAPlayWithNothingToHearOrGoneMeanwhileStartsNothing() async {
        let player = Player()
        let heard = PolkaHeardAlone<String>(player: player)
        heard.wire()
        var read = false
        heard.press("empty", over: 0..<960) { [self] in read = true; return [[note(0)], [note(1920)]] }
        await settle { read }
        await settle { heard.sounding != nil }
        XCTAssertNil(heard.sounding, "one of the two has no notes there")
        read = false
        heard.press("gone", over: 0..<960) { [self] in read = true; return [[note(0)]] }
        heard.forget()
        await settle { read }
        await settle { heard.sounding != nil }
        XCTAssertNil(heard.sounding)
        XCTAssertFalse(player.hearingAlone)
    }

    // MARK: - The keyboard

    func testTheFieldRisesOverAKeyboardAtTheScreensFootOnly() {
        let screen = PolkaSize.screenPortrait
        let height: CGFloat = 400
        let docked = CGRect(x: 0, y: screen.height - height, width: screen.width, height: height)
        XCTAssertEqual(PolkaKeyboardRoom.top(of: docked, in: screen), screen.height - height)
        XCTAssertNil(PolkaKeyboardRoom.top(of: docked.offsetBy(dx: 0, dy: height), in: screen), "gone below the screen")
        XCTAssertNil(PolkaKeyboardRoom.top(of: CGRect(x: 300, y: 500, width: 320, height: 260), in: screen), "floating")
        XCTAssertNil(PolkaKeyboardRoom.top(of: docked.offsetBy(dx: 0, dy: -100), in: screen), "split or undocked")
        XCTAssertEqual(PolkaKeyboardRoom.room(bottom: screen.height, keyboard: screen.height - height), height)
        XCTAssertEqual(PolkaKeyboardRoom.room(bottom: 300, keyboard: 600), 0, "a panel above it keeps its place")
        XCTAssertEqual(PolkaKeyboardRoom.room(bottom: 300, keyboard: nil), 0)
    }
}
