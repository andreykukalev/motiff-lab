import XCTest

@testable import MotiffLab

/// «Как сыграть» (v1.15 plan item 2): its rows come only from what music-core states for the selection (E-howto-1).
final class HowToPlayTests: XCTestCase {
    private func understanding(recurrencePlaces: String, simplify: Bool) throws -> Understanding {
        let tries = simplify ? #"[{"id": "v11.passing", "label": "Passing notes"}, {"id": "v6.simplify", "label": "Simplify"}]"# : "[]"
        return try XCTUnwrap(Understanding(answer: """
        {"motif": {"facts": [{"id": "melody.line", "lens": "melody", "text": "18 notes in the top line.", "tryChips": \(tries)}]},
         "structure": {"facts": [{"id": "structure.recurrences", "lens": "structure", "text": "The motif is heard twice more.",
                                  "brief": "The motif is heard twice more.", "places": \(recurrencePlaces)}]},
         "character": [{"id": "character.texture", "lens": "character", "text": "Texture: a melody over broken chords in the left hand."}],
         "harmony": {"facts": []}, "main": [], "strongest": [], "inStream": []}
        """))
    }

    func testTheRowsAreMusicCoresFactsAndWays() throws {
        let read = try understanding(
            recurrencePlaces: #"[{"label": "in bars 16–19 at the same pitch", "onset": 7200, "end": 8640}, {"label": "in bars 40–43 a perfect 4th higher", "onset": 18000, "end": 19440}]"#,
            simplify: true
        )
        XCTAssertEqual(HowToPlay.recurrences(read)?.claim, "The motif is heard twice more.")
        XCTAssertEqual(HowToPlay.recurrences(read)?.places.count, 2, "«Показать в нотах» rings each place")
        XCTAssertEqual(HowToPlay.texture(read)?.id, "character.texture")
        let simpler = try XCTUnwrap(HowToPlay.simpler(read))
        XCTAssertEqual(simpler.fact.id, "melody.line", "tried as Insights tries it, on the fact that offers it")
        XCTAssertEqual(simpler.way, Fact.Try(id: "v6.simplify", label: "Simplify"), "music-core's label")
    }

    /// v1.15: «Прыжки» is music-core's `character.leaps`, a place each; no row where it names none.
    func testTheJumpsRowIsMusicCoresFact() throws {
        let leaps = #"{"id": "character.leaps", "lens": "character", "text": "Hand jumps, an octave or more within a beat: left hand, bars 23–26: 4 jumps.", "brief": "Left hand, bars 23–26: 4 jumps.", "places": [{"label": "left hand, bars 23–26: 4 jumps", "onset": 0, "end": 1920}]}"#
        let read = try XCTUnwrap(Understanding(answer: """
        {"motif": {"facts": []}, "structure": {"facts": []}, "character": [\(leaps)], "harmony": {"facts": []}, "main": [], "strongest": [], "inStream": []}
        """))
        XCTAssertEqual(HowToPlay.leaps(read)?.claim, "Left hand, bars 23–26: 4 jumps.")
        XCTAssertEqual(HowToPlay.leaps(read)?.places.count, 1, "«Показать в нотах» rings each place")
        let calm = try understanding(recurrencePlaces: "[]", simplify: false)
        XCTAssertNil(HowToPlay.leaps(calm), "no jump: no row")
    }

    /// E-howto-1: a passage heard nowhere else has no «Учить меньше»; a way music-core does not offer is not offered.
    func testNoRowWhereMusicCoreStatesNothing() throws {
        let read = try understanding(recurrencePlaces: "[]", simplify: false)
        XCTAssertNil(HowToPlay.recurrences(read), "the fact says it is heard nowhere else: no row")
        XCTAssertNil(HowToPlay.simpler(read))
        XCTAssertNotNil(HowToPlay.texture(read))
    }
}
