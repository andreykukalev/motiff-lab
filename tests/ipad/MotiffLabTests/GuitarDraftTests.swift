import XCTest

@testable import MotiffLab

/// The guitar draft in the app (v1.9 и-4, ADR 0038 section 8; UX «Гитара в приложении»): music-core's answers read
/// (tests/contracts/facade-answers/drafts.guitar), the draft's row in Sources, its view shown as `drafts.guitar` answers
/// it with the notes the player moved told to the page, the library's badge and «Для гитары», and Insights' trials.
@MainActor
final class GuitarDraftTests: XCTestCase {
    private var defaults: UserDefaults!
    private let suite = "GuitarDraftTests"

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    private let version = GuitarDraftVersion(level: .melodyAndChords, strategy: .comfortable, capo: 0)

    /// «Сохранить для гитары» answers the sources with the guitar draft's version, which its row says in place of its
    /// places, with the guitar's icon; `drafts.guitar` reads as `guitar.view` with the draft's id, and after «Поставить
    /// сюда» the note the player moved is the one the page marks.
    func testTheGuitarDraftsAnswersRead() throws {
        let answers = try FacadeAnswerFixturesTests.answers("drafts.guitar")
        let saved = try XCTUnwrap(SourceLayers(answer: answers[0].text))
        let draft = try XCTUnwrap(saved.draft("d_0001"))
        XCTAssertEqual(draft.guitar, version)
        XCTAssertEqual(SourcesDraftRow.caption(draft, UIText(language: "en")), "from the file's notes · guitar: melody and chords · no capo")
        var other = draft
        other.guitar = GuitarDraftVersion(level: .melodyAndBass, strategy: .low, capo: 2)
        XCTAssertEqual(SourcesDraftRow.caption(other, UIText(language: "ru")).hasSuffix("гитара: мелодия и бас · каподастр: 2 лад"), true)

        let before = try XCTUnwrap(FacadeAnswer.decode(GuitarViewAnswer.self, answers[1].text, of: "drafts.guitar"))
        XCTAssertEqual(before.draft, "d_0001")
        XCTAssertEqual(before.moved, [], "nothing moved yet")
        XCTAssertTrue(before.notes.allSatisfy { $0.id.hasPrefix("v_0001.") }, "the draft's ids")
        let after = try XCTUnwrap(FacadeAnswer.decode(GuitarViewAnswer.self, answers[3].text, of: "drafts.guitar"))
        XCTAssertEqual(after.moved, ["v_0001.n_0003"])
        XCTAssertNil(try XCTUnwrap(FacadeAnswerFixturesTests.answers("guitar.view").first.flatMap { FacadeAnswer.decode(GuitarViewAnswer.self, $0.text, of: "guitar.view") }).notes.first?.chosen,
                     "guitar.view says nothing of the player's places")
    }

    /// A guitar draft's view shows the draft (`drafts.guitar` with its id), whatever the plan, offers no «Инструмент» and
    /// no trials, sounds its own notes with the guitar, and tells the page the notes the player moved.
    func testAGuitarDraftsViewShowsTheDraft() throws {
        let model = GuitarViewModel(defaults: defaults)
        model.open(nil, draft: DraftViewAnswer.Draft(id: "d_0001", name: "Guitar", places: [], shelf: [], guitar: version))
        XCTAssertEqual(model.draft, "d_0001")
        XCTAssertTrue(model.offered, "«Инструмент» for the notation alone")
        XCTAssertEqual(model.allowed.level, .melodyAndChords, "a saved draft shows as kept, Pro or not")
        let request = try XCTUnwrap(model.request(title: "T"))
        let fields = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(request.utf8)) as? [String: Any])
        XCTAssertEqual(fields["draft"] as? String, "d_0001")
        XCTAssertNil(fields["level"], "the draft keeps its version")

        let answers = try FacadeAnswerFixturesTests.answers("drafts.guitar")
        let after = try XCTUnwrap(FacadeAnswer.decode(GuitarViewAnswer.self, answers[3].text, of: "drafts.guitar"))
        _ = model.showing(ShownPages(pages: [], timemap: "[]", screen: false, changed: false), answer: after, request: request)
        XCTAssertEqual(model.sounding, GuitarPlay(level: .melodyAndChords, capo: 0, strategy: .comfortable),
                       "the draft's version sounds, its capo explicit, so «Голоса» apply")
        XCTAssertEqual(model.version, version, "the version shown as a draft keeps it")
        XCTAssertEqual(model.page(UIText(language: "en"))["moved"] as? [String], ["v_0001.n_0003"])

        XCTAssertTrue(model.choose { $0.display = .tab })
        model.open(nil, draft: DraftViewAnswer.Draft(id: "d_0001", name: "Guitar", places: [], shelf: [], guitar: version))
        XCTAssertEqual(model.allowed.display, .tab, "the same draft opened again after a step keeps its notation")
        let tab = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(try XCTUnwrap(model.request(title: "T")).utf8)) as? [String: Any])
        XCTAssertEqual(tab["display"] as? String, "tab")

        model.open(nil, draft: DraftViewAnswer.Draft(id: "d_0002", name: "Draft", places: [], shelf: []))
        XCTAssertNil(model.draft, "another draft is no guitar draft")
        XCTAssertFalse(model.allowed.guitar)
    }

    /// A note moved on the piece's own guitar view goes into the latest guitar draft of the version shown, else into a new
    /// one (lead's review of и-4): drafts of another version or no guitar draft are passed over.
    func testANoteMovedGoesIntoTheLatestDraftOfTheVersionShown() {
        let other = GuitarDraftVersion(level: .melody, strategy: .comfortable, capo: 0)
        var layers = SourceLayers()
        layers.drafts = [
            SourceLayers.Draft(id: "d_0001", name: "G1", caption: "", places: 1, shelf: 0, guitar: version),
            SourceLayers.Draft(id: "d_0002", name: "Piano", caption: "", places: 1, shelf: 0),
            SourceLayers.Draft(id: "d_0003", name: "G2", caption: "", places: 1, shelf: 0, guitar: version),
            SourceLayers.Draft(id: "d_0004", name: "G3", caption: "", places: 1, shelf: 0, guitar: other),
        ]
        XCTAssertEqual(layers.latestGuitarDraft(for: version)?.id, "d_0003")
        XCTAssertEqual(layers.latestGuitarDraft(for: other)?.id, "d_0004")
        XCTAssertNil(layers.latestGuitarDraft(for: GuitarDraftVersion(level: .melodyAndChords, strategy: .comfortable, capo: 2)), "none: a new one")
        XCTAssertNil(SourceLayers().latestGuitarDraft(for: version))
    }

    /// «Поставить сюда» from the piece's view into a kept draft (reviewer, round 1): the piece's note found by its id in the
    /// draft; where the draft has it at the place already, no step (music-core would refuse it as a bad request); a note
    /// the draft does not hold makes a new draft.
    func testANoteFromThePieceIsMovedOnlyWhereTheDraftDoesNotHaveItThere() throws {
        let answers = try FacadeAnswerFixturesTests.answers("drafts.guitar")
        let notes = try XCTUnwrap(FacadeAnswer.decode(GuitarViewAnswer.self, answers[1].text, of: "drafts.guitar")).notes
        let kept = try XCTUnwrap(notes.first { $0.id == "v_0001.n_0003" })
        let other = try XCTUnwrap(kept.alternatives.first)
        XCTAssertEqual(SourcesController.keptGuitarNote(notes, note: "n_0003", at: kept.position), .there)
        XCTAssertEqual(SourcesController.keptGuitarNote(notes, note: "n_0003", at: other), .move("v_0001.n_0003"))
        XCTAssertEqual(SourcesController.keptGuitarNote(notes, note: "n_9999", at: other), .absent)
    }

    /// Insights' trials (UX «Кнопки-пробы»): «Без каподастра» while a capo is used, «Ниже по грифу» while the fingering is
    /// «Удобная»; Pro, refused without it with the reason; with it tried on the page and put back by «Как было».
    func testTheTrialsAreProAndTakenBack() {
        XCTAssertEqual(GuitarTrial.offered(capo: 2, GuitarChoice(instrument: .guitar)), [.noCapo, .lower])
        XCTAssertEqual(GuitarTrial.offered(capo: 0, GuitarChoice(instrument: .guitar, strategy: .low)), [])

        let model = GuitarViewModel(defaults: defaults)
        model.open("p1")
        XCTAssertTrue(model.choose { $0.instrument = .guitar })
        XCTAssertFalse(model.tryOut(.lower))
        XCTAssertTrue(model.proAsked)
        XCTAssertNil(model.tried)

        model.allow(pro: true)
        XCTAssertTrue(model.tryOut(.noCapo))
        XCTAssertEqual(model.allowed.capo, 0)
        XCTAssertNotNil(model.tried)
        XCTAssertNil(model.tried?.capo, "the choice before: the capo music-core chooses")
        model.takeTrialBack()
        XCTAssertNil(model.tried)
        XCTAssertNil(model.choice.capo)
        XCTAssertEqual(GuitarChoice.saved("p1", in: defaults).capo, nil, "kept for the piece as it was")

        XCTAssertTrue(model.tryOut(.lower))
        XCTAssertTrue(model.choose { $0.display = .tab })
        XCTAssertNil(model.tried, "a choice in «Инструмент» keeps the trial: nothing to put back")
        XCTAssertEqual(model.choice.strategy, .low)
    }

    /// «Сохранить для гитары» without Pro: the menu says why.
    func testSavingWithoutProSaysWhy() {
        let model = GuitarViewModel(defaults: defaults)
        model.open("p1")
        model.refuseWithoutPro()
        XCTAssertTrue(model.proAsked)
    }

    /// The library: a piece with a guitar draft shows the guitar's icon last among its sources, and «Для гитары» keeps
    /// only such pieces.
    func testTheLibrarysGuitarBadgeAndFilter() throws {
        let answer = try JSONSerialization.data(withJSONObject: ["project": ["hasNotes": true, "guitar": true]])
        let summary = try XCTUnwrap(PieceSummary(answer: String(decoding: answer, as: UTF8.self)))
        XCTAssertTrue(summary.guitar)
        XCTAssertEqual(LibrarySource.of(summary), [.notes, .guitar])
        XCTAssertEqual(LibrarySource.guitar.icon, "guitar")
        XCTAssertEqual(LibrarySource.guitar.label(UIText(language: "ru")), "Гитарный черновик")

        var guitar = LibraryEntry(url: URL(fileURLWithPath: "/pieces/a.motiff.json"), title: "A", composer: nil, tags: [], modified: Date())
        guitar.sources = [.notes, .guitar]
        let piano = LibraryEntry(url: URL(fileURLWithPath: "/pieces/b.motiff.json"), title: "B", composer: nil, tags: [], modified: Date())
        var query = LibraryQuery()
        query.forGuitar = true
        XCTAssertTrue(query.narrows)
        XCTAssertEqual(LibraryShelf.apply([guitar, piano], query, locale: Locale(identifier: "en")).map(\.title), ["A"])
        XCTAssertEqual(LibraryShelf.apply([guitar, piano], LibraryQuery(), locale: Locale(identifier: "en")).map(\.title), ["A", "B"])
    }
}
