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

    /// A note moved on the piece's own guitar view goes into the latest guitar draft of the version shown, else into a new
    /// one (lead's review of и-4): drafts of another version or no guitar draft are passed over.
    func off_testANoteMovedGoesIntoTheLatestDraftOfTheVersionShown() {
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
    func off_testANoteFromThePieceIsMovedOnlyWhereTheDraftDoesNotHaveItThere() throws {
        let answers = try FacadeAnswerFixturesTests.answers("drafts.guitar")
        let notes = try XCTUnwrap(FacadeAnswer.decode(GuitarViewAnswer.self, answers[1].text, of: "drafts.guitar")).notes
        let kept = try XCTUnwrap(notes.first { $0.id == "v_0001.n_0003" })
        let other = try XCTUnwrap(kept.alternatives.first)
        XCTAssertEqual(SourcesController.keptGuitarNote(notes, note: "n_0003", at: kept.position), .there)
        XCTAssertEqual(SourcesController.keptGuitarNote(notes, note: "n_0003", at: other), .move("v_0001.n_0003"))
        XCTAssertEqual(SourcesController.keptGuitarNote(notes, note: "n_9999", at: other), .absent)
    }

    /// The library: a piece with a guitar draft shows the guitar's icon last among its sources, and «Для гитары» keeps
    /// only such pieces.
    func off_testTheLibrarysGuitarBadgeAndFilter() throws {
        let answer = try JSONSerialization.data(withJSONObject: ["project": ["hasNotes": true, "guitar": true]])
        let summary = try XCTUnwrap(PieceSummary(answer: String(decoding: answer, as: UTF8.self)))
        XCTAssertTrue(summary.guitar)
        XCTAssertEqual(LibrarySource.of(summary), [.notes, .guitar])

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
