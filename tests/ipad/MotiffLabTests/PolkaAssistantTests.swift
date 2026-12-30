import XCTest

@testable import MotiffLab

/// The assistant's panel over the piece (kit rules, «Ассистент в полную силу»; canvas B-24): the words of every answer of
/// the contract with what a touch of each does, and the room its field leaves the keyboard.
@MainActor
final class PolkaAssistantTests: XCTestCase {
    private let russian = UIText.of("ru")

    /// The answers of tests/contracts/assistant-answers.json, one for each board, by their id.
    private func answers() throws -> [String: AssistantAnswer] {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("contracts/assistant-answers.json")
        let cases = try XCTUnwrap(JSONValue.parse(Data(contentsOf: file)))["cases"]?.items ?? []
        return try Dictionary(uniqueKeysWithValues: cases.map { one -> (String, AssistantAnswer) in
            guard case let .answer(read)? = try AssistantReply(XCTUnwrap(one["reply"])) else { throw CocoaError(.coderReadCorrupt) }
            return (try XCTUnwrap(one["id"]?.string), read.answer)
        })
    }

    /// Every text of an answer: its point, what stands under it, its parts' paragraphs and its tables' cells.
    private func texts(_ answer: AssistantAnswer) -> [[AssistantAnswer.Inline]] {
        [answer.lead] + answer.parts.flatMap(\.blocks).flatMap { block -> [[AssistantAnswer.Inline]] in
            switch block {
            case let .text(inlines): [inlines]
            case let .table(table): table.rows.flatMap { $0 }
            case .rows, .places: []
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
        XCTAssertEqual(try touch("whatIsThis", "2–4"), .show(BarSpan(2, 4)))
        XCTAssertEqual(try touch("whatIsThis", "0.3–1"), .show(BarSpan(0, 1, pickup: BarBeat(bar: 0, beat: 3))))
        XCTAssertEqual(try touch("whatIsThis", "E"), .show(BarSpan(3, 3)), "the bars of the app's fact")
        XCTAssertEqual(try touch("twoSources", "ещё два раза"), .line("Мотив звучит ещё 2 раза, всегда на той же высоте."), "a fact of no one place")
        XCTAssertEqual(try touch("twoSources", "форма"), .line("Как пьеса сложена из частей: что возвращается и что новое."))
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
            return place?.address?.words(russian) ?? ""
        }
        XCTAssertEqual(spoken(2, 4), "такты 2–4")
        XCTAssertEqual(spoken(8, 8), "такт 8")
        XCTAssertEqual(spoken(6, 6, (2, nil)), "такт 6, доля 2")
        XCTAssertEqual(spoken(6, 8, (2, nil)), "с такта 6, доли 2, по такт 8")
        XCTAssertEqual(spoken(6, 8, (2, 1)), "с такта 6, доли 2, по такт 8, долю 1")
        XCTAssertEqual(spoken(0, 1, (3, nil)), "с затакта по такт 1")
        XCTAssertEqual(spoken(0, 0, (3, nil)), "затакт, доля 3")

        let answers = try self.answers()
        let undetermined = PolkaAnswerWords(answer: try XCTUnwrap(answers["undetermined"]), text: russian)
        XCTAssertEqual(undetermined.announced(note: nil), "Слышится ля минор, но в самих нотах он не дописан: в такт 8 нет терции.")
        XCTAssertEqual(
            undetermined.announced(note: "mentor.reason.timeout"),
            "Слышится ля минор, но в самих нотах он не дописан: в такт 8 нет терции. Ответ оборвался: модель не дописала его вовремя."
        )
        let offSubject = PolkaAnswerWords(answer: try XCTUnwrap(answers["offSubject"]), text: russian)
        XCTAssertEqual(offSubject.announced(note: nil), "Я здесь только для музыки и этой пьесы.")
    }

    // MARK: - The line over the field

    /// One line at most, and which; the word about Pro in no other place (#1181).
    func testOneLineStandsOverTheField() {
        func line(_ standing: String? = nil, pro: Bool? = true, listing: Bool = false, begun: Bool = false, choosing: Bool = false,
                  offers: Bool = true) -> PolkaAssistantFootLine? {
            .of(standing: standing, hasPro: pro, listing: listing, begun: begun, choosing: choosing, offers: offers)
        }
        XCTAssertNil(line(), "the ready questions are in the middle")
        XCTAssertEqual(line(pro: false), .pro)
        XCTAssertNil(line(pro: nil), "not known yet")
        XCTAssertEqual(line("mentor.offline", pro: false), .offline)
        XCTAssertEqual(line(pro: false, begun: true), .ready)
        XCTAssertEqual(line(pro: false, begun: true, offers: false), .pro)
        XCTAssertEqual(line(begun: true, choosing: true), .conversation)
        XCTAssertEqual(line("mentor.offline", begun: true), .offline)
        XCTAssertEqual(line("mentor.offline", begun: true, choosing: true), .conversation, "the way back is always there")
        XCTAssertNil(line("mentor.offline", listing: true, begun: true))
        XCTAssertNil(line("mentor.pro", pro: false), "the card says it")
        XCTAssertNil(line("mentor.signIn", pro: false, begun: true))
    }

    /// What a question came to is never hidden behind the ready questions; one of another conversation leaves them (E-assistant-1).
    func testAQuestionThatIsOverTakesTheReadyQuestionsAway() {
        XCTAssertTrue(PolkaAssistantConversation.leavesReady("a", current: "a", standing: nil), "its answer")
        XCTAssertTrue(PolkaAssistantConversation.leavesReady("a", current: nil, standing: "mentor.noConsent"), "the consent's list")
        XCTAssertTrue(PolkaAssistantConversation.leavesReady("a", current: "b", standing: "padAssistant.serverError"))
        XCTAssertFalse(PolkaAssistantConversation.leavesReady("a", current: "b", standing: nil))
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

    /// E-label-4: a popover over the shelf stands over the keyboard while its field is typed in, else by its tip.
    func testAPopoverOverTheShelfRisesOverTheKeyboard() {
        XCTAssertEqual(PolkaPopoverLayer.foot(700, keyboard: nil), 700)
        XCTAssertEqual(PolkaPopoverLayer.foot(700, keyboard: 400), 400 - PolkaSpace.sm)
        XCTAssertEqual(PolkaPopoverLayer.foot(300, keyboard: 400), 300, "above it already")
    }
}
