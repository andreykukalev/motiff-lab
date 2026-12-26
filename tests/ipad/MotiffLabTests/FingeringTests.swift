import CoreGraphics
import XCTest

@testable import MotiffLab

/// Piano fingering on the iPad (ADR 0039 with its note of 22 Dec 2026; canvas IN-29, IN-30): music-core's `fingering.suggest`
/// read, the request it is asked with (the passage, the hand kept, the semitones shown), the ways, «Показывать подсказку»,
/// «Сделать моими» with its way back, the digits drawn only at a way's points and never over the musician's own, the fingers'
/// tool and one digit touched, what a draft, a view only shown and another key keep, the musician's fingers in the marks,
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
        XCTAssertFalse(answer.ownPhrases)
        XCTAssertTrue(answer.strategies.allSatisfy { way in way.fingers.contains(where: \.key) && way.fingers.contains { !$0.key } }, "digits only at the way's points")
        XCTAssertTrue(answer.strategies.allSatisfy { !$0.summary.isEmpty && !$0.fingers.isEmpty && !$0.facts.isEmpty })
        XCTAssertTrue(answer.strategies.flatMap(\.fingers).allSatisfy { (1...5).contains($0.finger) && ["right", "left"].contains($0.hand) })
        XCTAssertFalse(answer.basis.isEmpty, "who chose the fingers, for which hand")
        XCTAssertNil(answer.handsNote, "Für Elise writes its hands")
        XCTAssertFalse(answer.differ.isEmpty)
        XCTAssertTrue(answer.strategies.flatMap(\.facts).allSatisfy { $0.id.hasPrefix("fingering.") && !$0.places.isEmpty })
        // Kit «Такты числами»: what the panel shows names a bar in numerals, what VoiceOver says in words.
        XCTAssertEqual(answer.strategies.map(\.summary), ["2 position shifts (in 3.), a stretch of a minor 3rd (in 2.).", "3 position shifts (in 2–3)."])
        XCTAssertEqual(answer.strategies.map(\.summarySpoken),
                       ["2 position shifts (in bar 3), a stretch of a minor 3rd (in bar 2).", "3 position shifts (in bars 2–3)."])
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

    /// The ways answered, the first at first; asked again (a digit changed) the way chosen is kept; an answer to an older
    /// call, or after the suggestion closed, is left.
    func testTheCardsWaysAndTheOneChosen() throws {
        let answer = try elise()
        let value = try XCTUnwrap(answer.value)
        let model = FingeringModel(defaults: defaults)
        let old = model.ask(for: passage(value))
        let ask = model.ask(for: passage(value))
        XCTAssertTrue(model.asking)
        XCTAssertFalse(model.answered(answer, to: old), "an older call is left")
        XCTAssertTrue(model.answered(answer, to: ask))
        XCTAssertFalse(model.asking)
        XCTAssertEqual(model.suggestion?.way?.strategy, "fewerShifts")
        XCTAssertTrue(model.choose("positions"))
        XCTAssertFalse(model.choose("positions"), "the same way again changes nothing")
        XCTAssertFalse(model.choose("guitar"), "only a way answered")
        let again = model.ask(for: passage(value))
        XCTAssertFalse(model.answered(answer, to: again), "the same answer: the page keeps what it shows")
        XCTAssertEqual(model.suggestion?.way?.strategy, "positions")
        let late = model.ask(for: passage(value))
        XCTAssertTrue(model.close())
        XCTAssertFalse(model.answered(answer, to: late))
        XCTAssertNil(model.suggestion)
        XCTAssertFalse(model.close(), "nothing more on the page")
    }

    /// A refusal leaves the suggestion before it.
    func testARefusalLeavesTheSuggestion() throws {
        let (model, value) = try shown()
        let ask = model.ask(for: passage(value))
        let refused = PieceCore.Answer<FingeringAnswer>(facadeRequest(["error": "badRequest", "message": "No notes."]), of: "fingering.suggest")
        XCTAssertFalse(model.answered(refused, to: ask))
        XCTAssertNotNil(model.suggestion)
    }

    /// The suggestion's digits are drawn only at the way's points (brief 4.10.22) and never where the musician's own
    /// show; «Сделать моими» makes the digits shown theirs in one change, here only: a draft, a view only shown and
    /// another key keep nothing (each says why).
    func testKeepMakesTheDigitsShownThePlayersOwnOnlyOnThePiecesNotes() throws {
        let (model, value) = try shown()
        let way = value.strategies[0]
        let points = way.fingers.filter(\.key)
        XCTAssertEqual(model.shown(own: [:]).map(\.noteId), points.map(\.noteId), "only the way's points")
        let own = [points[0].noteId: 1]
        let shown = model.shown(own: own)
        XCTAssertEqual(shown.count, points.count - 1)
        XCTAssertFalse(shown.contains { $0.noteId == points[0].noteId }, "the musician's own digit stays theirs")
        XCTAssertEqual(model.ownCount(own), 1)
        XCTAssertEqual(model.ownCount(["n_elsewhere": 2]), 0, "only the place's: «ваши 3 останутся» says them")
        let change = try XCTUnwrap(model.keep(own: own))
        XCTAssertEqual(change.set, shown.sorted { $0.noteId < $1.noteId })
        XCTAssertEqual(change.removed, [])
        XCTAssertEqual(change.before, [:])
        for keeping in [FingeringModel.Keeping.draft, .shownOnly, .otherKey] {
            XCTAssertNil(try self.shown(keeping: keeping).0.keep(own: [:]), "\(keeping): nothing kept")
            XCTAssertNotNil(keeping.why)
        }
        XCTAssertNil(FingeringModel.Keeping.keeps.why)
        XCTAssertEqual(FingeringModel.Keeping.otherKey.why, "fingering.otherKey")
    }

    /// IN-30: made theirs, the digits are held for «Вернуть» and the suggestion is off in this place, its ways kept; «Вернуть»
    /// hands the change over once, with the suggestion on again; a digit of them changed otherwise takes the way back away.
    func testMadeTheirsTheDigitsCanGoBackUntilOneIsChanged() throws {
        let (model, _) = try shown()
        let change = try XCTUnwrap(model.keep(own: [:]))
        model.noteKept(change)
        XCTAssertEqual(model.kept, change)
        XCTAssertFalse(model.hintOn)
        XCTAssertEqual(model.shown(own: [:]), [], "the suggestion's digits are off the notes")
        XCTAssertNotNil(model.suggestion?.way, "the ways stay to choose")
        XCTAssertNil(model.keep(own: [:]), "nothing shown is left to make theirs")
        XCTAssertEqual(model.undoneKept(), change)
        XCTAssertTrue(model.hintOn)
        XCTAssertNil(model.undoneKept(), "put back: nothing more to take back")

        model.noteKept(change)
        model.ownChanged(FingerChange(setting: ["n_elsewhere": 2], from: [:]))
        XCTAssertNotNil(model.kept, "another note's digit is no digit of these")
        let one = try XCTUnwrap(change.notes.first)
        model.ownChanged(FingerChange(setting: [one: 5], from: change.after))
        XCTAssertNil(model.kept)
        XCTAssertFalse(model.hintOn)
    }

    /// «Показывать подсказку» stays as the musician left it from place to place; what «Сделать моими» turned off is on again in
    /// the next place, and a change made for a place left meanwhile is not held.
    func testTheHintIsOnInTheNextPlaceUnlessTheMusicianTurnedItOff() throws {
        let (model, value) = try shown()
        let change = try XCTUnwrap(model.keep(own: [:]))
        model.noteKept(change)
        let next = FingeringModel.Passage(onset: 1920, end: 3840, notes: ["n_next"], keeping: .keeps, semitones: 0)
        _ = model.ask(for: next)
        XCTAssertTrue(model.hintOn)
        XCTAssertNil(model.kept, "«Вернуть» was the last place's")
        model.noteKept(change)
        XCTAssertNil(model.kept, "not this place's digits")
        model.show(hint: false)
        XCTAssertTrue(model.answered(try elise(), to: model.ask(for: passage(value))))
        XCTAssertEqual(model.shown(own: [:]), [])
        model.show(hint: true)
        XCTAssertFalse(model.shown(own: [:]).isEmpty)
        model.show(hint: false)
        model.open()
        XCTAssertTrue(model.hintOn, "another piece begins with it on")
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

    /// «Нужна одна цифра? Коснитесь её в нотах.»: with the panel's «Пальцы» open a note with a digit shown, blue or the
    /// musician's own, waits for a digit, which becomes the musician's own; one without a digit, or in a draft or another key, does
    /// not, and nothing takes a tap once the panel closed.
    func testADigitTouchedWithThePanelOpenIsChangedAlone() throws {
        let (model, value) = try shown()
        let point = try XCTUnwrap(value.strategies[0].fingers.first(where: \.key))
        let bare = try XCTUnwrap(value.strategies[0].fingers.first { !$0.key })
        XCTAssertFalse(model.pick(point.noteId, own: [:], ownEditable: true), "the panel is not open")
        model.show(panel: true)
        XCTAssertEqual(model.tappable(own: [:], ownEditable: true), model.shown(own: [:]).map(\.noteId).sorted())
        XCTAssertEqual(model.tappable(own: [:], ownEditable: false), [])
        XCTAssertFalse(model.pick(bare.noteId, own: [:], ownEditable: true), "no digit there")
        XCTAssertFalse(model.pick("n_elsewhere", own: ["n_elsewhere": 1], ownEditable: true), "another place's")
        XCTAssertTrue(model.pick(point.noteId, own: [:], ownEditable: true))
        XCTAssertEqual(model.picked, FingeringModel.Picked(noteId: point.noteId, finger: point.finger, removable: false))
        let other = point.finger == 5 ? 4 : point.finger + 1
        XCTAssertEqual(model.choose(other, own: [:]), FingerChange(setting: [point.noteId: other], from: [:]))
        XCTAssertNil(model.picked, "the note is let go")
        let own = [bare.noteId: 2]
        XCTAssertTrue(model.pick(bare.noteId, own: own, ownEditable: true))
        XCTAssertEqual(model.picked, FingeringModel.Picked(noteId: bare.noteId, finger: 2, removable: true))
        XCTAssertEqual(model.choose(nil, own: own)?.removed, [bare.noteId])
        model.show(panel: false)
        XCTAssertNil(model.taking)
        XCTAssertNotNil(model.suggestion, "the digits stay in the notes as the panel closes")
    }

    /// The pencil's tool «пальцы»: any note tapped waits for its digit where the musician's fingers can be set, their
    /// own finger marked; a digit changes their own fingering, the same digit nothing, «Убрать цифру» takes it away.
    /// The tool stays while a suggestion comes and goes.
    func testTheFingersToolChangesTheMusiciansOwn() throws {
        let (model, value) = try shown()
        let note = value.strategies[0].fingers[2]
        let own = [note.noteId: 3]
        model.take(tool: true)
        XCTAssertFalse(model.pick(note.noteId, own: own, ownEditable: false), "a draft, another key: no finger of their own is set there")
        XCTAssertTrue(model.pick(note.noteId, own: own, ownEditable: true))
        XCTAssertEqual(model.picked, FingeringModel.Picked(noteId: note.noteId, finger: 3, removable: true))
        XCTAssertNil(model.choose(3, own: own), "the same finger changes nothing")
        model.pick(note.noteId, own: own, ownEditable: true)
        XCTAssertEqual(model.choose(2, own: own), FingerChange(setting: [note.noteId: 2], from: own))
        model.pick(note.noteId, own: own, ownEditable: true)
        XCTAssertEqual(model.choose(nil, own: own)?.removed, [note.noteId], "«Убрать цифру» takes their finger away")
        XCTAssertTrue(model.pick("n_elsewhere", own: [:], ownEditable: true), "outside the passage too")
        XCTAssertTrue(model.close())
        XCTAssertEqual(model.taking, .tool)
        model.open()
        XCTAssertNil(model.taking, "another piece: the tool is put away")
    }

    /// The pencil has one tool on at a time (B-17, B-93): the fingers' tool puts the boundary tool away, which takes
    /// every tap on the sheet, and the other way round; put away, neither is on; what the open panel's «Пальцы»
    /// takes is not the pencil's, and is there again after the tool.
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
        pencil.take(.fingers)
        XCTAssertEqual(fingering.model.taking, .tool, "the tool goes first")
        pencil.take(nil)
        XCTAssertEqual(fingering.model.taking, .hint)
        XCTAssertNil(PolkaPencil.tool(boundary: signs.tool, taking: fingering.model.taking), "the panel shows no capsule")
    }

    /// «Сделать моими» is off where it would change nothing: every digit the way shows is the musician's already.
    func testKeepIsOffWhereItWouldChangeNothing() throws {
        let (model, value) = try shown()
        let all = Dictionary(value.strategies[0].fingers.map { ($0.noteId, $0.finger) }) { first, _ in first }
        XCTAssertNil(model.keep(own: all))
        XCTAssertNotNil(model.keep(own: [:]))
    }

    /// What the page is sent: the musician's own digits and the suggested ones apart, each by its note, whether a
    /// notehead takes a tap, the notes whose digit does and the note picked; with the suggestion closed, their own alone.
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
        model.show(panel: true)
        let point = try XCTUnwrap(value.strategies[0].fingers.first(where: \.key))
        await score.fingering.sendNow()
        let first = try XCTUnwrap(sent.last)
        XCTAssertEqual(first["notes"] as? Bool, false, "a notehead's tap is the music's: only the tool takes it")
        XCTAssertEqual(first["digits"] as? [String], [], "no piece of their own is open: no digit can be set")
        XCTAssertEqual((first["own"] as? [[String: Any]])?.count, 0)
        let suggested = try XCTUnwrap(first["suggested"] as? [[String: Any]])
        XCTAssertEqual(suggested.first?["id"] as? String, point.noteId)
        XCTAssertEqual(suggested.first?["text"] as? String, String(point.finger))
        XCTAssertTrue(first["picked"] is NSNull)
        score.fingering.close()
        await score.fingering.sendNow()
        let last = try XCTUnwrap(sent.last)
        XCTAssertEqual((last["suggested"] as? [[String: Any]])?.count, 0)
        XCTAssertNil(model.passage)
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
