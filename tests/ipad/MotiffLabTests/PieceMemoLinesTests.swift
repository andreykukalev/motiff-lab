import XCTest

@testable import MotiffLab

/// The memo line on a «Продолжить» card (v1.15 plan item 3, the lead's decision 6): kept on this iPad by file for each
/// environment's folder, replaced when the map is read again, gone with the piece; the path's line beside it (v1.16).
final class PieceMemoLinesTests: XCTestCase {
    private var defaults: UserDefaults!
    private let folder = URL(fileURLWithPath: "/Documents", isDirectory: true)

    override func setUp() {
        defaults = UserDefaults(suiteName: "memo-\(UUID().uuidString)")
    }

    func testALineIsKeptByFileAndReplacedWhenTheMapIsReadAgain() {
        let elise = folder.appendingPathComponent("elise.motiff")
        XCTAssertNil(PieceMemoLines.line(for: elise, language: "en", in: defaults), "before its map was read")
        PieceMemoLines.keep("A minor · 3/8 · Am E", language: "en", for: elise, in: defaults)
        XCTAssertEqual(PieceMemoLines.line(for: elise, language: "en", in: defaults), "A minor · 3/8 · Am E")
        PieceMemoLines.keep("A minor · 3/8 · Am E C", language: "en", for: elise, in: defaults)
        XCTAssertEqual(PieceMemoLines.line(for: elise, language: "en", in: defaults), "A minor · 3/8 · Am E C")
        XCTAssertNil(PieceMemoLines.line(for: folder.appendingPathComponent("other.motiff"), language: "en", in: defaults))
        let test = URL(fileURLWithPath: "/Documents/Test", isDirectory: true).appendingPathComponent("elise.motiff")
        XCTAssertNil(PieceMemoLines.line(for: test, language: "en", in: defaults), "another environment's folder keeps its own")
        PieceMemoLines.keep("", language: "en", for: elise, in: defaults)
        XCTAssertNil(PieceMemoLines.line(for: elise, language: "en", in: defaults), "a map that states nothing keeps no line")
    }

    /// E-memo: the line is kept in each interface language, so the card follows a language switch at once.
    func testTheLineIsKeptInEachLanguage() {
        let elise = folder.appendingPathComponent("elise.motiff")
        PieceMemoLines.keep("A minor · 3/8", language: "en", for: elise, in: defaults)
        PieceMemoLines.keep("ля минор · 3/8", language: "ru", for: elise, in: defaults)
        XCTAssertEqual(PieceMemoLines.line(for: elise, language: "en", in: defaults), "A minor · 3/8")
        XCTAssertEqual(PieceMemoLines.line(for: elise, language: "ru", in: defaults), "ля минор · 3/8")
        PieceMemoLines.forget(["elise.motiff"], folder: folder, in: defaults)
        XCTAssertNil(PieceMemoLines.line(for: elise, language: "ru", in: defaults), "a piece gone takes both")
    }

    /// The path's line (v1.16, E-path-8) is kept apart from the memo's, as 1.15 kept the memo, and goes with the piece.
    func testThePathsLineIsKeptBesideTheMemo() {
        let elise = folder.appendingPathComponent("elise.motiff")
        PieceMemoLines.keep("A minor · 3/8", language: "en", for: elise, in: defaults)
        XCTAssertNil(PieceMemoLines.line(for: elise, language: "en", kind: .path, in: defaults), "closed with no place worked at")
        PieceMemoLines.keep("Middle of section A: listened. Next: how to play", language: "en", for: elise, kind: .path, in: defaults)
        XCTAssertEqual(PieceMemoLines.line(for: elise, language: "en", in: defaults), "A minor · 3/8", "the memo stays")
        XCTAssertEqual(PieceMemoLines.line(for: elise, language: "en", kind: .path, in: defaults), "Middle of section A: listened. Next: how to play")
        PieceMemoLines.forget(["elise.motiff"], folder: folder, in: defaults)
        XCTAssertNil(PieceMemoLines.line(for: elise, language: "en", kind: .path, in: defaults), "a piece gone takes both lines")
    }

    func testAPieceGoneTakesItsLine() {
        let elise = folder.appendingPathComponent("elise.motiff")
        let other = folder.appendingPathComponent("other.motiff")
        PieceMemoLines.keep("A minor", language: "en", for: elise, in: defaults)
        PieceMemoLines.keep("C major", language: "en", for: other, in: defaults)
        PieceMemoLines.forget(["elise.motiff"], folder: folder, in: defaults)
        XCTAssertNil(PieceMemoLines.line(for: elise, language: "en", in: defaults))
        XCTAssertEqual(PieceMemoLines.line(for: other, language: "en", in: defaults), "C major")
    }

    /// The line is the opening key and metre and the main progression, or the chords the piece is built on where none is
    /// heard again: what music-core states only.
    func testTheLineIsTheOpeningKeyMetreAndMainChords() {
        var map = DnaMap()
        map.keys = [
            DnaMap.Key(label: "A minor", minor: true, inferred: false, onset: 0, end: 1440),
            DnaMap.Key(label: "C major", minor: false, inferred: false, onset: 1440, end: 2880),
        ]
        map.meter = [.init(signature: "3/8", firstBar: 0, lastBar: 96)]
        map.mainChords = [.init(symbol: "Am", degree: "i", function: "tonic", bars: [1]), .init(symbol: "E", degree: "V", function: "dominant", bars: [2])]
        let text = UIText(language: "en")
        XCTAssertEqual(PieceMemo.line(map, text), "A minor · 3/8 · Am E", "no progression heard again: the chords")
        map.progressions = [DnaMap.Progression(symbols: "Am → E → Am", steps: "T → D → T", line: "Section A stands on Am → E → Am · T → D → T · 7 times",
                                               sections: ["section_1"], passages: [])]
        XCTAssertEqual(PieceMemo.line(map, text), "A minor · 3/8 · Am → E → Am", "the main progression, not a list of chords (Andrei 20:54Z)")
        map.progressions = []
        map.mainChords = []
        map.keys[0].inferred = true
        XCTAssertEqual(PieceMemo.line(map, text), "A minor, assumed · 3/8", "an inferred key says so")
        XCTAssertEqual(PieceMemo.line(DnaMap(), text), "")
    }
}
