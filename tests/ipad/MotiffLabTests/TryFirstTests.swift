import XCTest

@testable import MotiffLab

/// «Сам» (v1.18 «Сначала сам», plan items 4 and 7, defaults 6): which hints the lens offers from what music-core answers
/// (E-self-3), what each draws on the closed notes, and the hints opened at a place kept on this iPad only, by the file
/// and the span (`TryFirstMemory`).
@MainActor
final class TryFirstTests: XCTestCase {
    private let suite = "TryFirstTests"

    override func tearDown() async throws {
        UserDefaults().removePersistentDomain(forName: suite)
    }

    private func understanding(_ tryFirst: String) throws -> Understanding {
        try XCTUnwrap(Understanding(answer: #"{"motif": {"facts": []}, "tryFirst": \#(tryFirst)}"#))
    }

    func testAHintMusicCoreCannotAnswerIsNotOffered() throws {
        let bare = try understanding("[]")
        XCTAssertEqual(TryFirst.hints(bare, closed: nil), [.rhythm, .roll], "no line, no key, no chords: never a guess")
        let full = try understanding("""
            [{"id": "tryFirst.contour", "text": "Up by steps."}, {"id": "tryFirst.firstNotes", "text": "Right hand: E5.",
              "places": [{"label": "right hand: E5", "onset": 0, "end": 120, "noteIds": ["n_1"]}]},
             {"id": "tryFirst.key", "text": "A minor."}, {"id": "tryFirst.chords", "text": "Am → E → Am."}]
            """)
        XCTAssertEqual(TryFirst.hints(full, closed: (true, true)), [.contour, .rhythm, .firstNote, .key, .chords, .roll, .right, .left])
        XCTAssertEqual(TryFirst.hints(full, closed: (false, true)), [.contour, .rhythm, .firstNote, .key, .chords, .roll, .left],
                       "only the left hand closed: no «Правая рука»")
        XCTAssertEqual(TryFirst.part(.firstNote, full), .notes(["n_1"]))
        XCTAssertEqual(TryFirst.part(.right, full), .hand(right: true))
        XCTAssertNil(TryFirst.part(.key, full), "words only")
        XCTAssertNil(TryFirst.part(.rhythm, full), "a line in the lens, nothing drawn on the closed notes (lead decision 14)")
        XCTAssertEqual(TryFirst.words(.chords, full)?.text, "Am → E → Am.")
    }

    func testAHintOpenedStaysOpenedAtItsPlaceOnThisIPadOnly() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let span = 1920.0..<3840.0
        let memory = TryFirstMemory(defaults: defaults)
        memory.load(file: "elise.motiff.json")
        memory.open(.rhythm, at: span)
        memory.open(.key, at: span)
        XCTAssertEqual(memory.opened(at: span), [.rhythm, .key])
        XCTAssertEqual(memory.opened(at: 3840.0..<5760.0), [], "another place")
        let tomorrow = TryFirstMemory(defaults: defaults)
        tomorrow.load(file: "elise.motiff.json")
        XCTAssertEqual(tomorrow.opened(at: span), [.rhythm, .key], "kept on this iPad")
        tomorrow.load(file: "other.motiff.json")
        XCTAssertEqual(tomorrow.opened(at: span), [], "another piece")
        let shown = TryFirstMemory(defaults: defaults)
        shown.load(file: nil)
        shown.open(.chords, at: span)
        XCTAssertEqual(shown.opened(at: span), [.chords], "a view shown over the piece: for the visit")
        let again = TryFirstMemory(defaults: defaults)
        again.load(file: "elise.motiff.json")
        XCTAssertEqual(again.opened(at: span), [.rhythm, .key], "and never kept")
    }
}
