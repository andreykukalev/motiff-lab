import CoreGraphics
import XCTest

@testable import MotiffLab

/// Piano fingering on the iPad (version 1.10, ADR 0039; the fingering spec items 1–9): music-core's `fingering.suggest`
/// read, the request it is asked with (the passage, «Моя рука», the fingers fixed, the semitones shown), the card's ways
/// and «Оставить», the 1–5 pad, what a draft, a view only shown and another key keep, the player's fingers in the marks,
/// the layer, the page's tap and Insights' group. The page's part (the digits' colours, a tap found, the ways' differences
/// marked): tests/shared/page-fingering.test.mjs.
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
        XCTAssertTrue(model.answered(answer, to: ask, text: .current))
        return (model, value)
    }

    func testMusicCoresSuggestionIsRead() throws {
        let answer = try XCTUnwrap(try elise().value)
        XCTAssertEqual(answer.strategies.map(\.strategy), ["fewerShifts", "positions", "phrases"])
        XCTAssertTrue(answer.strategies.allSatisfy { !$0.summary.isEmpty && !$0.fingers.isEmpty && !$0.facts.isEmpty })
        XCTAssertTrue(answer.strategies.flatMap(\.fingers).allSatisfy { (1...5).contains($0.finger) && ["right", "left"].contains($0.hand) })
        XCTAssertFalse(answer.basis.isEmpty, "who chose the fingers, for which hand")
        XCTAssertNil(answer.handsNote, "Für Elise writes its hands")
        XCTAssertFalse(answer.differ.isEmpty)
        XCTAssertTrue(answer.strategies.flatMap(\.facts).allSatisfy { $0.id.hasPrefix("fingering.") && !$0.places.isEmpty })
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

    /// The card shows the ways answered, the first at first; another way chosen tells its facts; asked again (a finger
    /// fixed) it keeps the way chosen; an answer to an older call, or after the card closed, is left.
    func testTheCardsWaysAndTheOneChosen() throws {
        let answer = try elise()
        let value = try XCTUnwrap(answer.value)
        let model = FingeringModel(defaults: defaults)
        var told: [[PlacedFact]] = []
        model.factsShown = { told.append($0) }
        let old = model.ask(for: passage(value))
        let ask = model.ask(for: passage(value))
        XCTAssertTrue(model.asking)
        XCTAssertFalse(model.answered(answer, to: old, text: .current), "an older call is left")
        XCTAssertTrue(model.answered(answer, to: ask, text: .current))
        XCTAssertFalse(model.asking)
        XCTAssertEqual(model.suggestion?.way?.strategy, "fewerShifts")
        XCTAssertEqual(told, [value.strategies[0].facts])
        XCTAssertTrue(model.choose("positions"))
        XCTAssertFalse(model.choose("positions"), "the same way again changes nothing")
        XCTAssertFalse(model.choose("guitar"), "only a way answered")
        XCTAssertEqual(told.last, value.strategies[1].facts)
        let again = model.ask(for: passage(value))
        XCTAssertFalse(model.answered(answer, to: again, text: .current), "the same answer: the page keeps what it shows")
        XCTAssertEqual(model.suggestion?.way?.strategy, "positions")
        let late = model.ask(for: passage(value))
        XCTAssertTrue(model.close())
        XCTAssertFalse(model.answered(answer, to: late, text: .current))
        XCTAssertNil(model.suggestion)
        XCTAssertEqual(told.last, [], "Insights' group goes with the card")
        XCTAssertFalse(model.close(), "nothing more on the page")
    }

    /// A refusal is said with music-core's words and leaves the suggestion before it.
    func testARefusalIsSaidAndTheSuggestionStays() throws {
        let (model, value) = try shown()
        let ask = model.ask(for: passage(value))
        let refused = PieceCore.Answer<FingeringAnswer>(facadeRequest(["error": "badRequest", "message": "No notes."]), of: "fingering.suggest")
        XCTAssertFalse(model.answered(refused, to: ask, text: .current))
        XCTAssertEqual(model.problem, "No notes.")
        XCTAssertNotNil(model.suggestion)
    }

    /// The suggestion's digits are engraved where the player's own do not show; «Оставить» makes them the player's in one
    /// change, here only: a draft, a view only shown and another key keep nothing (each says why).
    func testKeepMakesTheDigitsShownThePlayersOwnOnlyOnThePiecesNotes() throws {
        let (model, value) = try shown()
        let way = value.strategies[0]
        let own = [way.fingers[0].noteId: 1]
        let shown = model.shown(own: own)
        XCTAssertEqual(shown.count, way.fingers.count - 1)
        XCTAssertFalse(shown.contains { $0.noteId == way.fingers[0].noteId }, "the player's own digit stays theirs")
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

    /// The toast after «Оставить» shows the change kept; ✕ or «Отменить» puts it away and hands the change over once.
    func testTheToastAfterKeepHoldsTheChangeItCanTakeBack() throws {
        let (model, _) = try shown()
        let change = try XCTUnwrap(model.keep(own: [:]))
        XCTAssertNil(model.kept)
        model.showKept(change)
        XCTAssertEqual(model.kept?.change, change)
        XCTAssertEqual(model.closeKept(), change)
        XCTAssertNil(model.kept)
        XCTAssertNil(model.closeKept(), "put away: nothing to take back")
        XCTAssertFalse(UIText.current["fingering.kept"].isEmpty)
    }

    /// A way shown again is not engraved again: the layouts are kept by their options, the semitones and the fingers shown.
    func testLayoutsAreKeptByTheirOptionsSemitonesAndTheSuggestedFingers() {
        let options = Engraver.a4(evenBars: false)
        XCTAssertEqual(LargerNotesModel.made(options, 0), options, "as written, no suggestion: the options alone")
        let one = [FingerPick(noteId: "n_1", finger: 1), FingerPick(noteId: "n_2", finger: 3)]
        let other = [FingerPick(noteId: "n_1", finger: 2), FingerPick(noteId: "n_2", finger: 3)]
        XCTAssertEqual(LargerNotesModel.made(options, 0, fingers: one), LargerNotesModel.made(options, 0, fingers: one))
        XCTAssertNotEqual(LargerNotesModel.made(options, 0, fingers: one), LargerNotesModel.made(options, 0, fingers: other))
        XCTAssertNotEqual(LargerNotesModel.made(options, 0, fingers: one), options)
        XCTAssertNotEqual(LargerNotesModel.made(options, 3, fingers: one), LargerNotesModel.made(options, 0, fingers: one), "another key")
    }

    /// In another key the suggestion is engraved in the same notation request as the notes moved: "semitones" and
    /// "suggestedFingers" together, the digit plum on the moved pages (v1.10, key-ipad merged).
    func testTheSuggestionIsEngravedInTheKeyShownInOneRequest() async throws {
        let example = try XCTUnwrap(KitPiece.example)
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        defer { _ = MusicCore.close(piece: piece.id) }
        let moved = FingeringModel.Passage(onset: 0, end: 1920, notes: [], keeping: .otherKey, semitones: 3)
        let answer = await PieceCore(piece: piece.id).fingeringSuggest(facadeRequest(FingeringModel.request(moved, hand: .medium, fixed: [:])))
        let finger = try XCTUnwrap(answer.value?.strategies.first?.fingers.first)
        let pick = FingerPick(noteId: finger.noteId, finger: finger.finger)
        let engraving = try Engraver.engrave(piece: piece.id, title: example.title, semitones: 3, fingers: [pick]).get()
        let written = try Engraver.engrave(piece: piece.id, title: example.title, fingers: [pick]).get()
        XCTAssertNotEqual(engraving.pages, written.pages, "the notes moved")
        XCTAssertTrue(engraving.pages.joined().contains("fing-\(pick.noteId)"), "the suggested digit on the moved pages")
    }

    /// The pad: on a note of the passage a finger is fixed and the rest asked again around it (the request carries it),
    /// «Убрать» lets it go; elsewhere the player's own finger is changed, where the player may finger here at all.
    func testThePadFixesAFingerInThePassageAndChangesTheOwnElsewhere() throws {
        let (model, value) = try shown()
        let note = value.strategies[0].fingers[2]
        XCTAssertTrue(model.pick(note.noteId, at: CGPoint(x: 10, y: 20), own: [:], ownEditable: true))
        XCTAssertEqual(model.pad?.finger, note.finger, "the suggested finger marked")
        XCTAssertEqual(model.pad?.removable, false)
        XCTAssertTrue(model.movePad(to: CGPoint(x: 10, y: 60)))
        XCTAssertEqual(model.pad?.at, CGPoint(x: 10, y: 60))
        let other = note.finger == 5 ? 1 : note.finger + 1
        XCTAssertEqual(model.choose(other, own: [:]), .askAgain)
        XCTAssertNil(model.pad, "the pad closes")
        let ask = model.ask(for: passage(value))
        let fields = try XCTUnwrap(facadeObject(ask.request))
        XCTAssertEqual((fields["fixed"] as? [[String: Any]])?.first?["noteId"] as? String, note.noteId)
        model.pick(note.noteId, at: .zero, own: [:], ownEditable: true)
        XCTAssertEqual(model.pad?.finger, other)
        XCTAssertEqual(model.pad?.removable, true)
        XCTAssertEqual(model.choose(nil, own: [:]), .askAgain)
        XCTAssertNil(model.suggestion?.fixed[note.noteId])

        let own = ["n_9999": 3]
        XCTAssertFalse(model.pick("n_9999", at: .zero, own: own, ownEditable: false), "a draft, another key: no own finger outside the passage")
        XCTAssertTrue(model.pick("n_9999", at: .zero, own: own, ownEditable: true))
        XCTAssertEqual(model.pad?.finger, 3)
        XCTAssertEqual(model.choose(4, own: own), .own(FingerChange(setting: ["n_9999": 4], from: own)))
        model.pick("n_9999", at: .zero, own: own, ownEditable: true)
        XCTAssertNil(model.choose(3, own: own), "the same finger changes nothing")
        model.pick("n_9999", at: .zero, own: own, ownEditable: true)
        guard case .own(let removed)? = model.choose(nil, own: own) else { return XCTFail("«Убрать» takes the player's finger away") }
        XCTAssertEqual(removed.removed, ["n_9999"])
        XCTAssertEqual(removed.reversed.set, [FingerPick(noteId: "n_9999", finger: 3)], "Undo puts it back")
        model.closePad()
        XCTAssertFalse(model.movePad(to: .zero))
    }

    /// The pad on a note of the passage that has the player's own finger: the suggestion leaves that digit as it is
    /// (`shown`), so the pick changes the player's own finger, never a fixed one dropped unseen (review 1).
    func testThePadOnTheirOwnFingerInThePassageChangesTheirOwn() throws {
        let (model, value) = try shown()
        let note = value.strategies[0].fingers[2]
        let own = [note.noteId: 3]
        XCTAssertFalse(model.shown(own: own).contains { $0.noteId == note.noteId })
        XCTAssertTrue(model.pick(note.noteId, at: .zero, own: own, ownEditable: true))
        XCTAssertEqual(model.pad?.finger, 3, "their own finger marked")
        XCTAssertEqual(model.choose(2, own: own), .own(FingerChange(setting: [note.noteId: 2], from: own)))
        XCTAssertNil(model.suggestion?.fixed[note.noteId], "nothing fixed")
        model.pick(note.noteId, at: .zero, own: own, ownEditable: true)
        guard case .own(let removed)? = model.choose(nil, own: own) else { return XCTFail("«Убрать» takes their finger away") }
        XCTAssertEqual(removed.removed, [note.noteId])
    }

    /// «Оставить» is off where it would change nothing: every digit the way shows is the player's already (review 2).
    func testKeepIsOffWhereItWouldChangeNothing() throws {
        let (model, value) = try shown()
        let all = Dictionary(value.strategies[0].fingers.map { ($0.noteId, $0.finger) }) { first, _ in first }
        XCTAssertNil(model.keep(own: all))
        XCTAssertNotNil(model.keep(own: [:]))
    }

    /// Every engraving of the notes is counted as it begins, so a suggestion engraved meanwhile is not drawn over the
    /// notes as they were (`showFingers`, v1.10 review).
    func testEachEngravingOfTheNotesIsCountedAsItBegins() async {
        // The controller takes its piece as the screen's web view shows it (`ScoreWebView` → `show`), not from the workspace.
        let score = ScoreController()
        score.show(OpenPiece(id: 9999, title: "None", pages: [], timemap: "[]"), dark: false)
        XCTAssertEqual(score.notesEngravings, 0)
        await score.engraveScore()
        XCTAssertEqual(score.notesEngravings, 1, "counted though music-core has no such piece")
    }

    /// The card closed before music-core answered (still asking): the page is told it no longer takes a notehead's tap,
    /// though no suggestion was engraved (review 2).
    func testClosingTheCardWithNoSuggestionTellsThePage() async {
        let score = ScoreController()
        let page = RecordingScorePage()
        let told = expectation(description: "the page is told")
        var notes: Bool?
        page.called = { command, argument in
            guard command == .fingering else { return }
            notes = (argument as? [String: Any])?["notes"] as? Bool
            told.fulfill()
        }
        score.scorePage = page
        score.shown = true
        _ = score.fingering.ask(for: FingeringModel.Passage(onset: 0, end: 1920, notes: ["n_1"], keeping: .keeps, semitones: 0))
        score.closeFingering()
        await fulfillment(of: [told], timeout: 2)
        XCTAssertEqual(notes, false)
        XCTAssertNil(score.fingering.passage)
    }

    func testThePlayersFingeringIsReadFromTheMarks() {
        let shelf = MarksShelf(object: ["fingering": [["noteId": "n_1", "finger": 3], ["noteId": "n_2", "finger": 5]]])
        XCTAssertEqual(shelf.fingers, ["n_1": 3, "n_2": 5])
        XCTAssertEqual(MarksShelf(object: [:]).fingers, [:])
    }

    func testADigitTappedReachesSwiftWithWhereItIs() throws {
        let events = PageEvent.events(in: ["finger": "n_0003", "left": 120, "top": 400, "bottom": 416])
        guard case let .finger(id, left, bottom, top)? = events.first else { return XCTFail("a digit: \(events)") }
        XCTAssertEqual(id, "n_0003")
        XCTAssertEqual(left, 120)
        XCTAssertEqual(bottom, 416)
        XCTAssertEqual(top, 400)
        XCTAssertEqual(events.first?.markHeight, 16)
    }

    /// «Аппликатура» in the selection's menu: over notes, a view only shown and a draft included; not on a guitar version.
    func testTheMenuOffersFingeringOverThePianosNotes() {
        XCTAssertTrue(SelectionActions.offersFingering(notes: true, guitar: false))
        XCTAssertFalse(SelectionActions.offersFingering(notes: false, guitar: false))
        XCTAssertFalse(SelectionActions.offersFingering(notes: true, guitar: true), "the guitar's fingers are the guitar's")
    }

    /// The selection's actions on the shelf (v1.11, the lead's decision 6), in the order they give way to «Ещё…» from the
    /// last: Фокус (not while the Pen writes), Черновик, Аппликатура, Инсайты (over notes only); on a view only shown no
    /// Insights.
    func testTheShelfHoldsTheSelectionsActionsInTheirOrder() {
        let offered = SelectionActions.offered(viewOnly: false, notes: true, guitar: false)
        XCTAssertEqual(SelectionActions.actions(offered: offered, penOn: false, draft: true, fingering: true), [.focus, .draft, .fingering, .insights])
        XCTAssertEqual(SelectionActions.actions(offered: offered, penOn: true, draft: false, fingering: true), [.fingering, .insights])
        XCTAssertEqual(SelectionActions.actions(offered: [], penOn: false, draft: true, fingering: true), [.focus, .draft, .fingering])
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
        XCTAssertEqual(UIText.current["settings.hand.medium"].isEmpty, false)
    }
}
