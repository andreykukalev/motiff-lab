import CoreGraphics
import XCTest

@testable import MotiffLab

/// Piano fingering on the iPad (ADR 0039 with its note of 22 Dec 2026; canvas IN-29, IN-30): music-core's `fingering.suggest`
/// read, the request it is asked with (the passage, the hand kept, the semitones shown), the ways to choose from, the digits
/// drawn only at a way's points and never over the musician's own, the musician's own digit set with the pencil's tool and in the
/// panel, what a draft, a view only shown and another key do not take, the musician's fingers in the marks,
/// what the page is sent and its tap. The page's part (the layer over the notes, a tap found): tests/shared/page-fingering.test.mjs.
@MainActor
final class FingeringTests: XCTestCase {
    private var defaults: UserDefaults!
    private let suite = "FingeringTests"

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    /// Für Elise's bars 1–4 as music-core suggests them (tests/contracts/facade-answers/fingering.suggest.json).
    private func elise() throws -> PieceCore.Answer<FingeringAnswer> {
        let (_, kept) = try XCTUnwrap(FacadeAnswerFixturesTests.answers("fingering.suggest").first)
        return PieceCore.Answer<FingeringAnswer>(kept, of: "fingering.suggest")
    }

    private func passage(_ answer: FingeringAnswer, keeping: FingeringModel.Keeping = .keeps, semitones: Int = 0) -> FingeringModel.Passage {
        let notes = Set(answer.strategies.flatMap(\.fingers).map(\.noteId))
        return FingeringModel.Passage(onset: 0, end: 1920, notes: notes, keeping: keeping, semitones: semitones)
    }

    /// A model with the suggestion for bars 1–4 shown.
    private func shown(keeping: FingeringModel.Keeping = .keeps) throws -> (FingeringModel, FingeringAnswer) {
        let answer = try elise()
        let value = try XCTUnwrap(answer.value)
        let model = FingeringModel(defaults: defaults)
        let ask = model.ask(for: passage(value, keeping: keeping))
        XCTAssertTrue(model.answered(answer, to: ask))
        return (model, value)
    }

    func testMusicCoresSuggestionIsRead() throws {
        let answer = try XCTUnwrap(try elise().value)
        XCTAssertEqual(answer.strategies.map(\.strategy), ["fewerShifts", "positions"], "no phrases of the musician's own: «По фразам» is not worked out")
        XCTAssertTrue(answer.strategies.allSatisfy { way in way.fingers.contains(where: \.key) && way.fingers.contains { !$0.key } }, "digits only at the way's points")
        XCTAssertTrue(answer.strategies.flatMap(\.fingers).allSatisfy { (1...5).contains($0.finger) })
        XCTAssertTrue(answer.strategies.flatMap(\.facts).allSatisfy { $0.id.hasPrefix("fingering.") && !$0.places.isEmpty })
        // Kit «Такты числами»: what a screen shows names a bar in numerals, what VoiceOver says in words.
        XCTAssertTrue(answer.strategies.flatMap(\.facts).allSatisfy { !$0.text.contains("bar") && $0.spoken?.contains("bar") == true })
    }

    /// The request names the selection's span, the hand this iPad keeps («Средняя» until chosen) and the semitones shown only
    /// when the notes are moved; both hands and every way are music-core's defaults.
    func testTheRequestNamesTheSpanTheHandAndTheSemitones() throws {
        XCTAssertEqual(HandSize.saved(in: defaults), .medium)
        let moved = FingeringModel.Passage(onset: 480, end: 3840, notes: ["n_1"], keeping: .otherKey, semitones: -3)
        XCTAssertEqual(facadeRequest(FingeringModel.request(moved, hand: .large)),
                       facadeRequest(["span": ["onset": 480, "end": 3840], "handSize": "large", "semitones": -3]))
        let written = FingeringModel.Passage(onset: 0, end: 960, notes: [], keeping: .keeps, semitones: 0)
        XCTAssertEqual(facadeRequest(FingeringModel.request(written, hand: .medium)), facadeRequest(["span": ["onset": 0, "end": 960], "handSize": "medium"]))
        let span = FingeringModel.request(written, hand: .medium)["span"] as? [String: Any]
        XCTAssertTrue(span?["onset"] is Int && span?["end"] is Int, "ticks sent whole, as every other call's span")
        HandSize.small.keep(in: defaults)
        let ask = FingeringModel(defaults: defaults).ask(for: written)
        XCTAssertEqual(ask.request, facadeRequest(["span": ["onset": 0, "end": 960], "handSize": "small"]), "«Моя рука» sent as handSize")
    }

    /// The ways answered, the first at first; the one chosen stays for another place (test 19: «смените способ»), a new piece begins
    /// anew; an answer to an older call, or after the suggestion closed, is left.
    func testTheWaysAndTheOneChosen() throws {
        let answer = try elise()
        let value = try XCTUnwrap(answer.value)
        let model = FingeringModel(defaults: defaults)
        let old = model.ask(for: passage(value))
        let ask = model.ask(for: passage(value))
        XCTAssertFalse(model.answered(answer, to: old), "an older call is left")
        XCTAssertTrue(model.answered(answer, to: ask))
        XCTAssertEqual(model.ways(own: [:]).map(\.strategy), ["fewerShifts", "positions"])
        XCTAssertEqual(model.way(own: [:])?.strategy, "fewerShifts")
        let before = model.shown(own: [:])
        model.choose(way: "positions")
        XCTAssertNotEqual(model.shown(own: [:]), before, "its digits at once")
        XCTAssertFalse(model.answered(answer, to: model.ask(for: passage(value))), "the same answer changes nothing")
        XCTAssertNotNil(model.suggestion, "the same place asked again keeps what shows until the answer")

        let next = model.ask(for: passage(value, semitones: 2))
        XCTAssertNil(model.suggestion, "another place's digits are not this one's")
        XCTAssertTrue(model.answered(answer, to: next))
        XCTAssertEqual(model.way(own: [:])?.strategy, "positions")
        let late = model.ask(for: passage(value))
        model.close()
        XCTAssertFalse(model.answered(answer, to: late), "closed before the answer")
        XCTAssertNil(model.passage)
        model.open()
        XCTAssertNil(model.strategy)
    }

    /// A refusal leaves the suggestion before it.
    func testARefusalLeavesTheSuggestion() throws {
        let (model, value) = try shown()
        let ask = model.ask(for: passage(value))
        let refused = PieceCore.Answer<FingeringAnswer>(facadeRequest(["error": "badRequest", "message": "No notes."]), of: "fingering.suggest")
        XCTAssertFalse(model.answered(refused, to: ask))
        XCTAssertNotNil(model.suggestion)
    }

    /// Two ways, by how much the hand moves; «По фразам» is none of them (IN-29), and ways that draw the same digits are one.
    func testWaysThatDrawTheSameAreOne() throws {
        func way(_ strategy: String, _ fingers: [(String, Int, Bool)]) -> [String: Any] {
            ["strategy": strategy, "facts": [Any](), "fingers": fingers.map { ["noteId": $0.0, "finger": $0.1, "key": $0.2] as [String: Any] }]
        }
        func model(_ ways: [String: Any]...) throws -> FingeringModel {
            let answer = PieceCore.Answer<FingeringAnswer>(facadeRequest(["strategies": ways, "unfingered": [String]()]), of: "fingering.suggest")
            let model = FingeringModel(defaults: defaults), value = try XCTUnwrap(answer.value)
            XCTAssertTrue(model.answered(answer, to: model.ask(for: passage(value))))
            return model
        }
        let few = way("fewerShifts", [("a", 1, true), ("b", 2, true), ("c", 3, false)])
        XCTAssertEqual(try model(few, way("positions", [("a", 1, true), ("b", 2, true), ("c", 4, false)])).ways(own: [:]).map(\.strategy), ["fewerShifts"],
                       "apart only where no digit is drawn")
        let other = try model(few, way("positions", [("a", 1, true), ("b", 3, true), ("c", 3, false)]), way("phrases", [("a", 5, true)]))
        XCTAssertEqual(other.ways(own: [:]).map(\.strategy), ["fewerShifts", "positions"])
        XCTAssertEqual(other.ways(own: ["b": 4]).map(\.strategy), ["fewerShifts"], "the musician's own digit stands where they differed")
        XCTAssertTrue(try model().ways(own: [:]).isEmpty)
    }

    /// The suggestion's digits are drawn only at the way's points (brief 4.10.22) and never where the musician's own show.
    func testTheDigitsShownAreTheWaysPointsWithoutTheMusiciansOwn() throws {
        let (model, value) = try shown()
        let points = value.strategies[0].fingers.filter(\.key)
        XCTAssertEqual(model.shown(own: [:]).map(\.noteId), points.map(\.noteId))
        let shown = model.shown(own: [points[0].noteId: 1])
        XCTAssertEqual(shown.count, points.count - 1)
        XCTAssertFalse(shown.contains { $0.noteId == points[0].noteId }, "the musician's own digit stands there")
        XCTAssertNil(FingeringModel.Keeping.keeps.why)
        for keeping in [FingeringModel.Keeping.draft, .shownOnly, .otherKey] { XCTAssertNotNil(keeping.why, "\(keeping): no own digit is set") }
    }

    /// The piano's fingers are never engraved (ADR 0039, the note of 22 Dec 2026): the notation asked for carries none,
    /// so a suggestion shown, kept or taken away engraves no note again. What music-core writes is compared, not the
    /// pages: Verovio gives the elements of each document it loads new ids, so no two engravings are the same text.
    func testTheNotationCarriesNoFingers() async throws {
        let example = try XCTUnwrap(KitPiece.example)
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        defer { _ = MusicCore.close(piece: piece.id) }
        let passage = FingeringModel.Passage(onset: 0, end: 1920, notes: [], keeping: .keeps, semitones: 0)
        let answer = await PieceCore(piece: piece.id).fingeringSuggest(facadeRequest(FingeringModel.request(passage, hand: .medium)))
        let finger = try XCTUnwrap(answer.value?.strategies.first?.fingers.first)
        let id = piece.id
        let before = await MusicCore.run { PieceCore(piece: id).send(.notation) }
        let set = facadeRequest(["fingers": [FingerPick(noteId: finger.noteId, finger: finger.finger).fields]])
        _ = await MusicCore.run { PieceCore(piece: id).send(.fingeringSet, set) }
        let notation = await MusicCore.run { PieceCore(piece: id).send(.notation) }
        XCTAssertEqual(notation, before, "the musician's own finger changes nothing music-core writes for the engraver")
        let engraving = try Engraver.engrave(piece: piece.id, title: example.title).get()
        XCTAssertFalse(engraving.pages.joined().contains("fing-"), "no digit is engraved")
    }

    /// Test 19 with «Пальцы» open: a note of the place touched waits for its digit, the printed one marked while it shows; a digit
    /// chosen is the musician's own, the printed one's too; a note outside the place, a draft or another key takes none.
    func testADigitSetInThePanelIsTheMusiciansOwn() throws {
        let (model, value) = try shown()
        let note = try XCTUnwrap(value.strategies[0].fingers.first(where: \.key))
        XCTAssertFalse(model.pick(note.noteId, own: [:], ownEditable: true, suggested: true), "nothing asks for a note yet")
        model.show(panel: true)
        XCTAssertEqual(model.taking, .panel)
        XCTAssertFalse(model.pick("n_elsewhere", own: [:], ownEditable: true, suggested: true))
        XCTAssertFalse(model.pick(note.noteId, own: [:], ownEditable: false, suggested: true))
        XCTAssertTrue(model.pick(note.noteId, own: [:], ownEditable: true, suggested: false))
        XCTAssertNil(model.picked?.finger, "no digit stands at it")
        XCTAssertTrue(model.pick(note.noteId, own: [:], ownEditable: true, suggested: true))
        XCTAssertEqual(model.picked, FingeringModel.Picked(noteId: note.noteId, finger: note.finger, removable: false))
        XCTAssertEqual(model.choose(note.finger, own: [:]), FingerChange(setting: [note.noteId: note.finger], from: [:]))
        XCTAssertNil(model.picked, "the note is let go")
        XCTAssertTrue(model.pick(note.noteId, own: [note.noteId: 2], ownEditable: true, suggested: true))
        XCTAssertEqual(model.picked, FingeringModel.Picked(noteId: note.noteId, finger: 2, removable: true))
        XCTAssertEqual(model.choose(nil, own: [note.noteId: 2])?.removed, [note.noteId])

        model.pick(note.noteId, own: [:], ownEditable: true, suggested: true)
        model.show(panel: false)
        XCTAssertNil(model.taking)
        XCTAssertNil(model.picked, "the panel closed")
    }

    /// The kit's piece with «Пальцы» open and its digits in the notes, at its phrase `phrase`.
    private func fingersOpen(at phrase: Int) async throws -> OpenedKitSession {
        let kit = try await OpenedKitSession.open(sound: false)
        kit.session.score.reading.turn(to: .fingers)
        kit.session.score.fingering.show(panel: true)
        kit.session.score.reading.showFingers(true)
        await choose(phrase, in: kit)
        return kit
    }

    /// Another phrase chosen, and its suggestion there.
    private func choose(_ phrase: Int, in kit: OpenedKitSession, line: UInt = #line) async {
        let span = PhrasePlace(unit: kit.units[phrase]).span, model = kit.session.score.fingering.model
        await kit.session.score.select(span.lowerBound, span.upperBound)
        await until { model.passage?.onset == span.lowerBound && model.suggestion != nil }
        XCTAssertEqual(model.passage?.onset, span.lowerBound, line: line)
        XCTAssertNotNil(model.suggestion, line: line)
    }

    /// The digits follow the place with the panel open, never an empty panel, and closed; other notes or another key are asked for anew.
    func testTheDigitsFollowThePlace() async throws {
        let kit = try await fingersOpen(at: 1)
        defer { kit.close() }
        let score = kit.session.score, model = score.fingering.model
        await choose(2, in: kit)
        score.fingering.show(panel: false)
        score.reading.turn(to: nil)
        XCTAssertNotNil(model.passage, "«Показывать в нотах» stays after the panel")
        await choose(0, in: kit)

        model.close()
        await score.fingering.rendered()
        await until { model.suggestion != nil }
        XCTAssertNotNil(model.suggestion, "the notes changed and engraved again")
        score.reading.showFingers(false)
        XCTAssertNil(model.passage)
    }

    /// Test 19 on the piece: the rest is worked out again around a digit set, and again once the tool's «Отменить» took one back; the
    /// musician's own stay with the switch off.
    func testTheRestIsWorkedOutAgainAroundTheMusiciansOwn() async throws {
        let kit = try await fingersOpen(at: 1)
        defer { kit.close() }
        let score = kit.session.score, fingering = score.fingering, model = fingering.model
        func answered(_ id: String) -> Int? { model.way(own: [:])?.fingers.first { $0.noteId == id }?.finger }
        let digit = try XCTUnwrap(model.shown(own: [:]).first), finger = digit.finger == 3 ? 4 : 3
        fingering.pick(note: digit.noteId)
        fingering.choose(finger: finger)
        await until { answered(digit.noteId) == finger }
        XCTAssertEqual(answered(digit.noteId), finger)
        XCTAssertEqual(score.ownFingers, [digit.noteId: finger])

        fingering.take(tool: true)
        fingering.pick(note: digit.noteId)
        fingering.choose(finger: digit.finger)
        await until { answered(digit.noteId) == digit.finger }
        XCTAssertEqual(answered(digit.noteId), digit.finger)
        fingering.undoDigit()
        await until { answered(digit.noteId) == finger }
        XCTAssertEqual(answered(digit.noteId), finger, "asked again after «Отменить»")

        score.reading.turn(to: nil)
        score.reading.showFingers(false)
        XCTAssertEqual(score.ownFingers, [digit.noteId: finger])
    }

    /// E-fingers-18: VoiceOver's «Нота» goes from the start of the place chosen now, an earlier one too.
    func testTheNoteElementStartsAtTheNewPlace() async throws {
        let kit = try await fingersOpen(at: 2)
        defer { kit.close() }
        let fingering = kit.session.score.fingering, model = fingering.model
        await until { !fingering.notes.notes.isEmpty }
        fingering.stepNote(forward: true)
        XCTAssertNotNil(model.picked)
        fingering.choose(finger: 3)
        await choose(0, in: kit)
        fingering.stepNote(forward: true)
        let passage = try XCTUnwrap(model.passage)
        XCTAssertEqual(model.picked?.noteId, fingering.notes.notes.first { passage.notes.contains($0.id) }?.id)
    }

    /// The pencil's tool «пальцы»: any note tapped waits for its digit where the musician's fingers can be set, their
    /// own finger marked; a digit changes their own fingering, the same digit nothing, «Убрать цифру» takes it away.
    /// The tool stays while a suggestion comes and goes, and over the panel open.
    func testTheFingersToolChangesTheMusiciansOwn() throws {
        let (model, value) = try shown()
        let note = value.strategies[0].fingers[2]
        let own = [note.noteId: 3]
        model.show(panel: true)
        model.take(tool: true)
        XCTAssertEqual(model.taking, .tool)
        XCTAssertFalse(model.pick(note.noteId, own: own, ownEditable: false, suggested: false), "a draft, another key: no finger of their own is set there")
        XCTAssertTrue(model.pick(note.noteId, own: own, ownEditable: true, suggested: false))
        XCTAssertEqual(model.picked, FingeringModel.Picked(noteId: note.noteId, finger: 3, removable: true))
        XCTAssertNil(model.choose(3, own: own), "the same finger changes nothing")
        model.pick(note.noteId, own: own, ownEditable: true, suggested: false)
        XCTAssertEqual(model.choose(2, own: own), FingerChange(setting: [note.noteId: 2], from: own))
        XCTAssertTrue(model.pick("n_elsewhere", own: [:], ownEditable: true, suggested: false), "outside the passage too")
        model.close()
        XCTAssertEqual(model.taking, .tool)
        XCTAssertNotNil(model.picked, "the tool's note is not the suggestion's")
        model.open()
        XCTAssertEqual(model.taking, .panel, "another piece: the tool is put away, the panel is still open")
    }

    /// The pencil has one tool on at a time (B-17, B-93): the fingers' tool puts the boundary tool away, which takes
    /// every tap on the sheet, and the other way round; put away, neither is on; «Пальцы» open
    /// is not the pencil's.
    func testThePencilHasOneToolOnAtATime() async throws {
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "ru", title: example.title).get()
        defer { _ = MusicCore.close(piece: piece.id) }
        let session = PolkaPieceSession(piece: piece)
        session.score.scorePage = RecordingScorePage()
        let (signs, fingering) = (session.score.phraseSigns, session.score.fingering)
        let pencil = PolkaPencil(session)
        pencil.take(.boundary)
        XCTAssertEqual(PolkaPencil.tool(boundary: signs.tool, taking: fingering.model.taking), .boundary)
        pencil.take(.fingers)
        XCTAssertFalse(signs.tool)
        XCTAssertEqual(fingering.model.taking, .tool)
        XCTAssertEqual(PolkaPencil.tool(boundary: signs.tool, taking: fingering.model.taking), .fingers)
        pencil.take(.boundary)
        XCTAssertTrue(signs.tool)
        XCTAssertNil(fingering.model.taking)
        pencil.take(nil)
        XCTAssertNil(PolkaPencil.tool(boundary: signs.tool, taking: fingering.model.taking))
        fingering.show(panel: true)
        pencil.take(nil)
        XCTAssertEqual(fingering.model.taking, .panel)
        XCTAssertNil(PolkaPencil.tool(boundary: signs.tool, taking: fingering.model.taking), "the panel shows no capsule")
    }

    /// What the page is sent: the musician's own digits and the suggested ones apart, each by its note, only while «Показывать в
    /// нотах» is on; the notes whose tap it names, and the note picked.
    func testThePageIsSentTheDigitsToDrawOverTheNotes() async throws {
        let answer = try elise()
        let value = try XCTUnwrap(answer.value)
        let score = ScoreController()
        let model = score.fingering.model
        XCTAssertTrue(model.answered(answer, to: model.ask(for: passage(value))))
        let page = RecordingScorePage()
        var sent: [[String: Any]] = []
        page.called = { command, argument in
            if command == .fingering, let fields = argument as? [String: Any] { sent.append(fields) }
        }
        score.scorePage = page
        score.shown = true
        model.take(tool: true)
        let point = try XCTUnwrap(value.strategies[0].fingers.first(where: \.key))
        await score.fingering.sendNow()
        XCTAssertEqual((sent.last?["suggested"] as? [Any])?.count, 0, "the switch is off")
        score.reading.model.turnFingers(true)
        await score.fingering.sendNow()
        let first = try XCTUnwrap(sent.last)
        XCTAssertEqual(first["notes"] as? String, "all")
        XCTAssertEqual((first["own"] as? [[String: Any]])?.count, 0)
        let suggested = try XCTUnwrap(first["suggested"] as? [[String: Any]])
        XCTAssertEqual(suggested.first?["id"] as? String, point.noteId)
        XCTAssertEqual(suggested.first?["text"] as? String, String(point.finger))
        XCTAssertTrue(first["picked"] is NSNull)
        model.take(tool: false)
        model.show(panel: true)
        await score.fingering.sendNow()
        XCTAssertEqual(sent.last?["notes"] as? [String], [], "no piece of the musician's here: no digit is set")
        model.show(panel: false)
        await score.fingering.sendNow()
        XCTAssertEqual(sent.last?["notes"] as? [String], [])
    }

    func testThePlayersFingeringIsReadFromTheMarks() {
        let shelf = MarksShelf(object: ["fingering": [["noteId": "n_1", "finger": 3], ["noteId": "n_2", "finger": 5]]])
        XCTAssertEqual(shelf.fingers, ["n_1": 3, "n_2": 5])
        XCTAssertEqual(MarksShelf(object: [:]).fingers, [:])
    }

    func testANoteheadTappedReachesSwiftWithWhereItIs() throws {
        let events = PageEvent.events(in: ["finger": "n_0003", "left": 120, "top": 400, "bottom": 416])
        guard case let .finger(id, left, bottom, top)? = events.first else { return XCTFail("a notehead: \(events)") }
        XCTAssertEqual(id, "n_0003")
        XCTAssertEqual(left, 120)
        XCTAssertEqual(bottom, 416)
        XCTAssertEqual(top, 400)
        XCTAssertEqual(events.first?.markHeight, 16)
    }

    /// Insights' «Как подобрана аппликатура»: the way's facts under their own lens while the suggestion shows, inferred,
    /// with their places; gone with it, the filter to it too.
    func testTheWaysFactsAreInsightsFingeringGroup() throws {
        let value = try XCTUnwrap(try elise().value)
        let insights = InsightsController()
        insights.showFingering(value.strategies[0].facts)
        XCTAssertEqual(insights.lenses, [Fact.fingeringLens])
        XCTAssertEqual(insights.fingeringShown.map(\.id), value.strategies[0].facts.map(\.id))
        XCTAssertTrue(insights.fingering.allSatisfy { $0.certainty == "inferred" && !$0.places.isEmpty })
        insights.filter(Fact.fingeringLens)
        insights.showFingering([])
        XCTAssertNil(insights.lens, "the filter goes with the facts")
        XCTAssertEqual(insights.lenses, [])
    }

    /// «Моя рука»: «Средняя» until chosen, kept on this iPad; what is kept that is no size reads as «Средняя».
    func testTheHandIsKeptOnThisIPad() {
        XCTAssertEqual(HandSize.saved(in: defaults), .medium)
        HandSize.large.keep(in: defaults)
        XCTAssertEqual(HandSize.saved(in: defaults), .large)
        defaults.set("huge", forKey: HandSize.key)
        XCTAssertEqual(HandSize.saved(in: defaults), .medium)
    }
}
