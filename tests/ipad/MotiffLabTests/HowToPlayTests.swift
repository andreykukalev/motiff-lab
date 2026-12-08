import XCTest

@testable import MotiffLab

/// «Как сыграть» (v1.15 plan item 2, v1.16 items 1–3): its rows come only from what music-core states for the selection
/// (E-howto-1).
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

    /// v1.16: «Из каких кусков» is music-core's `character.figures`, a place a line with its bars; «Где трудно» its
    /// `character.work`, a place each, or its line that there is none (E-howto-6); the hands' guess said (E-howto-8).
    func testThePiecesAndTheWorkRowsAreMusicCoresFacts() throws {
        let figures = #"{"id": "character.figures", "lens": "character", "certainty": "inferred", "text": "Левая: аккорды целиком.", "places": [{"label": "Левая: аккорды целиком", "bars": "такты 32–33, 35–36", "onset": 0, "end": 1920}]}"#
        let work = #"{"id": "character.work", "lens": "character", "text": "Середина раздела B: правая бежит тридцать вторыми.", "places": [{"label": "Середина раздела B: правая бежит тридцать вторыми", "bars": "такты 31–37", "onset": 10800, "end": 13320}]}"#
        let read = try XCTUnwrap(Understanding(answer: """
        {"motif": {"facts": []}, "structure": {"facts": []}, "character": [\(figures), \(work)], "harmony": {"facts": []}, "main": [], "strongest": [], "inStream": []}
        """))
        let pieces = try XCTUnwrap(HowToPlay.figures(read))
        XCTAssertEqual(pieces.places.map(\.bars), ["такты 32–33, 35–36"], "the bars said small after the line")
        XCTAssertEqual(pieces.certainty, "inferred", "«Руки определены приложением» under it")
        let hard = try XCTUnwrap(HowToPlay.work(read))
        XCTAssertEqual(hard.places.first?.label, "Середина раздела B: правая бежит тридцать вторыми")
        XCTAssertEqual(hard.places.first.map { $0.onset..<$0.end }, 10800.0..<13320.0, "«Медленно здесь» selects and loops this")

        let none = #"{"id": "character.work", "lens": "character", "text": "Быстрых пробегов, прыжков и плотных аккордов здесь нет.", "places": []}"#
        let calm = try XCTUnwrap(Understanding(answer: """
        {"motif": {"facts": []}, "structure": {"facts": []}, "character": [\(none)], "harmony": {"facts": []}, "main": [], "strongest": [], "inStream": []}
        """))
        XCTAssertEqual(HowToPlay.work(calm)?.claim, "Быстрых пробегов, прыжков и плотных аккордов здесь нет.", "the honest line, no place")
        XCTAssertNil(HowToPlay.figures(calm), "no figure named: no row")
        let untimed = try understanding(recurrencePlaces: "[]", simplify: false)
        XCTAssertNil(HowToPlay.work(untimed), "no tempo, no work fact: no row")
    }

    /// v1.16: «Как читать эти знаки» lists music-core's signs as it states them, in its order (E-signs-1).
    func testTheSignsAreMusicCoresInItsOrder() throws {
        let read = try XCTUnwrap(Understanding(answer: """
        {"motif": {"facts": []}, "structure": {"facts": []}, "character": [], "harmony": {"facts": []}, "main": [], "strongest": [], "inStream": [],
         "signs": [{"kind": "timeSignature", "text": "Размер 3/8: в такте 3 восьмых, считайте до 3", "where": "такт 1"},
                   {"kind": "treble", "text": "Скрипичный ключ: нота на второй линии снизу — соль первой октавы", "where": "в начале каждой строки"}]}
        """))
        XCTAssertEqual(read.signs.map(\.kind), ["timeSignature", "treble"])
        XCTAssertEqual(read.signs.last?.place, "в начале каждой строки")
        let unsigned = try understanding(recurrencePlaces: "[]", simplify: false)
        XCTAssertEqual(unsigned.signs, [], "none drawn: no row")
    }

    /// E-howto-1: a passage heard nowhere else has no «Учить меньше»; a way music-core does not offer is not offered.
    func testNoRowWhereMusicCoreStatesNothing() throws {
        let read = try understanding(recurrencePlaces: "[]", simplify: false)
        XCTAssertNil(HowToPlay.recurrences(read), "the fact says it is heard nowhere else: no row")
        XCTAssertNil(HowToPlay.simpler(read))
        XCTAssertNotNil(HowToPlay.texture(read))
    }
}
