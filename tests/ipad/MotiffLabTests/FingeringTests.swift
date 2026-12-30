import CoreGraphics
import XCTest

@testable import MotiffLab

/// Piano fingering on the iPad (ADR 0039 with its note of 22 Dec 2026; 2.0 stage 3): music-core's `fingering.suggest`
/// read, the request it is asked with (the passage, the hand kept, the fingers pinned, the semitones shown), the ways
/// and «Оставить как свои», the digits drawn only at a way's points and never over the musician's own, the fingers'
/// tool and a finger pinned, what a draft, a view only shown and another key keep, the musician's fingers in the marks,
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

    /// The request names the selection's span, the hand this iPad keeps («Средняя» until chosen), the fingers fixed in
    /// order and the semitones shown only when the notes are moved; both hands and every way are music-core's defaults.
    func testTheRequestNamesTheSpanTheHandTheFixedFingersAndTheSemitones() throws {
        XCTAssertEqual(HandSize.saved(in: defaults), .medium)
        let moved = FingeringModel.Passage(onset: 480, end: 3840, notes: ["n_1"], keeping: .otherKey, semitones: -3)
        let fields = FingeringModel.request(moved, hand: .large, fixed: ["n_2": 4, "n_1": 1])
        XCTAssertEqual(facadeRequest(fields), facadeRequest([
            "span": ["onset": 480, "end": 3840], "handSize": "large", "semitones": -3,
            "fixed": [["noteId": "n_1", "finger": 1], ["noteId": "n_2", "finger": 4]],
        ]))
        let written = FingeringModel.Passage(onset: 0, end: 960, notes: [], keeping: .keeps, semitones: 0)
        XCTAssertEqual(facadeRequest(FingeringModel.request(written, hand: .medium, fixed: [:])), facadeRequest(["span": ["onset": 0, "end": 960], "handSize": "medium"]))
        let span = FingeringModel.request(written, hand: .medium, fixed: [:])["span"] as? [String: Any]
        XCTAssertTrue(span?["onset"] is Int && span?["end"] is Int, "ticks sent whole, as every other call's span")
        HandSize.small.keep(in: defaults)
        let ask = FingeringModel(defaults: defaults).ask(for: written)
        XCTAssertEqual(ask.request, facadeRequest(["span": ["onset": 0, "end": 960], "handSize": "small"]), "«Моя рука» sent as handSize")
    }

    /// The ways answered, the first at first; asked again (a finger pinned) the way chosen is kept; an answer to an older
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
    /// show; «Оставить как свои» makes the digits shown theirs in one change, here only: a draft, a view only shown and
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
        XCTAssertEqual(model.ownInPassage, [], "music-core answered no digit of their own: no word about them")
        XCTAssertTrue(Set(model.differ(own: own)).isSubset(of: Set(shown.map(\.noteId))))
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

    /// After «Оставить» the change kept is held for the notice's «Отменить», which hands it over once.
    func testTheToastAfterKeepHoldsTheChangeItCanTakeBack() throws {
        let (model, _) = try shown()
        let change = try XCTUnwrap(model.keep(own: [:]))
        XCTAssertNil(model.kept)
        model.noteKept(change)
        XCTAssertEqual(model.kept, change)
        XCTAssertEqual(model.closeKept(), change)
        XCTAssertNil(model.kept)
        XCTAssertNil(model.closeKept(), "put away: nothing to take back")
    }

    /// The piano's fingers are never engraved (ADR 0039, the note of 22 Dec 2026): the notation asked for carries none,
    /// so a suggestion shown, kept or taken away engraves no note again. What music-core writes is compared, not the
    /// pages: Verovio gives the elements of each document it loads new ids, so no two engravings are the same text.
    func testTheNotationCarriesNoFingers() async throws {
        let example = try XCTUnwrap(KitPiece.example)
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        defer { _ = MusicCore.close(piece: piece.id) }
        let passage = FingeringModel.Passage(onset: 0, end: 1920, notes: [], keeping: .keeps, semitones: 0)
        let answer = await PieceCore(piece: piece.id).fingeringSuggest(facadeRequest(FingeringModel.request(passage, hand: .medium, fixed: [:])))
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

    /// «Закрепить свой палец»: a note of the passage tapped waits for its digit with the suggested finger marked; a
    /// digit pins it and the rest is asked again around it (the request carries it, and the digit is drawn though no
    /// point of the way), «Убрать цифру» lets it go; a note outside the passage, or one with the musician's own
    /// finger, is not picked; nothing takes a tap until something asks for it.
    func testAFingerPinnedIsAConditionTheRestIsAskedAgainAround() throws {
        let (model, value) = try shown()
        let note = try XCTUnwrap(value.strategies[0].fingers.first { !$0.key })
        XCTAssertFalse(model.pick(note.noteId, own: [:], ownEditable: true), "nothing asks for a note yet")
        model.take(.pinning)
        XCTAssertFalse(model.pick("n_elsewhere", own: [:], ownEditable: true))
        XCTAssertFalse(model.pick(note.noteId, own: [note.noteId: 2], ownEditable: true), "their own digit is the tool's to change")
        XCTAssertTrue(model.pick(note.noteId, own: [:], ownEditable: false))
        XCTAssertEqual(model.picked, FingeringModel.Picked(noteId: note.noteId, finger: note.finger, removable: false))
        let other = note.finger == 5 ? 4 : note.finger + 1
        XCTAssertEqual(model.choose(other, own: [:]), .askAgain)
        XCTAssertNil(model.picked, "the note is let go")
        XCTAssertEqual(model.suggestion?.fixed, [note.noteId: other])
        let request = try XCTUnwrap(facadeObject(model.ask(for: passage(value)).request))
        XCTAssertEqual((request["fixed"] as? [[String: Any]])?.first?["noteId"] as? String, note.noteId)
        XCTAssertTrue(model.shown(own: [:]).contains { $0.noteId == note.noteId }, "the pinned finger is drawn")
        model.pick(note.noteId, own: [:], ownEditable: false)
        XCTAssertEqual(model.picked?.removable, true)
        XCTAssertEqual(model.choose(nil, own: [:]), .askAgain)
        XCTAssertEqual(model.suggestion?.fixed, [:])
        XCTAssertTrue(model.close())
        XCTAssertNil(model.taking, "pinning goes with the suggestion")
    }

    /// The panel closed and opened again (IN-02): the way chosen and the finger pinned are as they were; another passage begins anew,
    /// and a finger the musician has set there since is no pinned one.
    func testTheSuggestionComesBackAsItWasLeft() throws {
        let (model, value) = try shown()
        let answer = try elise(), note = try XCTUnwrap(value.strategies[0].fingers.first)
        func pinned(_ ask: FingeringModel.Ask) -> Int? { (facadeObject(ask.request)?["fixed"] as? [Any])?.count }
        XCTAssertTrue(model.choose("positions"))
        model.take(.pinning)
        model.pick(note.noteId, own: [:], ownEditable: true)
        XCTAssertEqual(model.choose(note.finger == 5 ? 4 : note.finger + 1, own: [:]), .askAgain)
        XCTAssertTrue(model.close())
        XCTAssertNil(pinned(model.ask(for: passage(value), own: [note.noteId: 2])), "their own digit there now")
        XCTAssertFalse(model.close(), "closed before the answer")
        let again = model.ask(for: passage(value))
        XCTAssertEqual(pinned(again), 1)
        XCTAssertTrue(model.answered(answer, to: again))
        XCTAssertEqual(model.suggestion?.way?.strategy, "positions")
        XCTAssertTrue(model.close())
        _ = model.ask(for: passage(value, semitones: 2))
        _ = model.close()
        XCTAssertNil(pinned(model.ask(for: passage(value))), "another passage in between: from its start")
    }

    /// «Оставить как свои» leaves the suggestion open, worked out again round the digits kept (IN-02), and so does «Вернуть».
    func testTheSuggestionStaysOnceItsDigitsAreKept() async throws {
        let kit = try await OpenedKitSession.open(sound: false)
        defer { kit.close() }
        let score = kit.session.score, model = score.fingering.model, place = PhrasePlace(unit: kit.units[1])
        await score.select(place.span.lowerBound, place.span.upperBound)
        score.fingering.suggest()
        await until { model.suggestion != nil }
        XCTAssertEqual(model.ownInPassage, [])
        score.fingering.keep()
        await until { !model.ownInPassage.isEmpty }
        XCTAssertFalse(model.ownInPassage.isEmpty)
        XCTAssertFalse(score.ownFingers.isEmpty)
        score.fingering.undoKept()
        await until { model.ownInPassage.isEmpty }
        XCTAssertNotNil(model.suggestion)
        XCTAssertEqual(model.ownInPassage, [])
        XCTAssertTrue(score.ownFingers.isEmpty)
    }

    /// The pencil's tool «пальцы»: any note tapped waits for its digit where the musician's fingers can be set, their
    /// own finger marked; a digit changes their own fingering, the same digit nothing, «Убрать цифру» takes it away.
    /// The tool stays while a suggestion comes and goes.
    func testTheFingersToolChangesTheMusiciansOwn() throws {
        let (model, value) = try shown()
        let note = value.strategies[0].fingers[2]
        let own = [note.noteId: 3]
        model.take(.tool)
        XCTAssertFalse(model.pick(note.noteId, own: own, ownEditable: false), "a draft, another key: no finger of their own is set there")
        XCTAssertTrue(model.pick(note.noteId, own: own, ownEditable: true))
        XCTAssertEqual(model.picked, FingeringModel.Picked(noteId: note.noteId, finger: 3, removable: true))
        XCTAssertNil(model.choose(3, own: own), "the same finger changes nothing")
        model.pick(note.noteId, own: own, ownEditable: true)
        XCTAssertEqual(model.choose(2, own: own), .own(FingerChange(setting: [note.noteId: 2], from: own)))
        XCTAssertNil(model.suggestion?.fixed[note.noteId], "nothing pinned")
        model.pick(note.noteId, own: own, ownEditable: true)
        guard case .own(let removed)? = model.choose(nil, own: own) else { return XCTFail("«Убрать цифру» takes their finger away") }
        XCTAssertEqual(removed.removed, [note.noteId])
        XCTAssertTrue(model.pick("n_elsewhere", own: [:], ownEditable: true), "outside the passage too")
        XCTAssertTrue(model.close())
        XCTAssertEqual(model.taking, .tool)
        model.open()
        XCTAssertNil(model.taking, "another piece: the tool is put away")
    }

    /// The pencil has one tool on at a time (B-17, B-93): the fingers' tool puts the boundary tool away, which takes
    /// every tap on the sheet, and the other way round; put away, neither is on; a finger being pinned in a suggestion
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
        fingering.take(.pinning)
        pencil.take(nil)
        XCTAssertEqual(fingering.model.taking, .pinning)
        XCTAssertNil(PolkaPencil.tool(boundary: signs.tool, taking: fingering.model.taking), "pinning shows no capsule")
    }

    /// «Оставить как свои» is off where it would change nothing: every digit the way shows is the musician's already.
    func testKeepIsOffWhereItWouldChangeNothing() throws {
        let (model, value) = try shown()
        let all = Dictionary(value.strategies[0].fingers.map { ($0.noteId, $0.finger) }) { first, _ in first }
        XCTAssertNil(model.keep(own: all))
        XCTAssertNotNil(model.keep(own: [:]))
    }

    /// What the page is sent: the musician's own digits and the suggested ones apart, each by its note, where the ways
    /// differ, whether a notehead takes a tap and the note picked; with the suggestion closed, their own alone.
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
        model.take(.pinning)
        let point = try XCTUnwrap(value.strategies[0].fingers.first(where: \.key))
        await score.fingering.sendNow()
        let first = try XCTUnwrap(sent.last)
        XCTAssertEqual(first["notes"] as? Bool, true)
        XCTAssertEqual((first["own"] as? [[String: Any]])?.count, 0)
        let suggested = try XCTUnwrap(first["suggested"] as? [[String: Any]])
        XCTAssertEqual(suggested.first?["id"] as? String, point.noteId)
        XCTAssertEqual(suggested.first?["text"] as? String, String(point.finger))
        XCTAssertTrue(first["picked"] is NSNull)
        score.fingering.close()
        await score.fingering.sendNow()
        let last = try XCTUnwrap(sent.last)
        XCTAssertEqual(last["notes"] as? Bool, false, "pinning went with the suggestion")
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
