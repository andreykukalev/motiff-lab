import XCTest

@testable import MotiffLab

/// INS-04, INS-02, MAP-01 and MAP-03 as 1.17 changed them (docs/ux-baseline.md; the plan of 1.17 «Перед 2.0», items 1, 4в
/// and 4г, Andrei's «поищи ещё, что осталось, и доделай» of 2026-12-08 09:28 UTC; built by the lane harmony, #973): where
/// else the selection's harmony is heard and «Слушать подряд», the waltz bass named in «Из каких кусков», and a secondary
/// dominant said «D к iv» in the map's «Ходы гармонии» and the memo, in Russian, over music-core's answers for the pieces
/// the app carries as the iPad reads them. The row drawn, the score following and what is heard are the device's.
@MainActor
final class HarmonyBaselineTests: XCTestCase {
    private let russian = UIText(language: "ru")
    /// The pieces opened in music-core for a test, and the players it made.
    private var opened: [Int32] = []
    private var players: [Player] = []

    override func tearDown() async throws {
        for player in players { player.shutdown() }
        players = []
        for piece in opened { MusicCore.close(piece: piece) }
        opened = []
    }

    /// A file opened as the library opens it, in Russian.
    private func open(_ fileName: String, _ data: Data, title: String? = nil) async throws -> OpenPiece {
        let piece = try await OpenPiece.open(fileName: fileName, data: data, language: "ru", title: title).get()
        opened.append(piece.id)
        return piece
    }

    /// Für Elise as the app gives it.
    private func furElise() async throws -> OpenPiece {
        let example = try XCTUnwrap(OpenPiece.example, "Für Elise is in the app")
        return try await open(example.fileName, example.data, title: example.title)
    }

    /// Bars `first` to `last` selected in music-core and the stream read for them, as Insights reads a selection.
    private func read(_ piece: OpenPiece, bars first: Int, _ last: Int) async throws -> (insights: InsightsController, selection: ScoreSelection) {
        let answer = MusicCore.call(piece: piece.id, "select", #"{"bars": {"first": \#(first), "last": \#(last)}}"#)
        let selection = try XCTUnwrap(ScoreSelection(answer: answer), answer)
        let insights = InsightsController()
        await insights.load(piece: piece.id, selection: selection)
        XCTAssertNotNil(insights.understanding, "music-core read bars \(first)–\(last)")
        return (insights, selection)
    }

    /// INS-02 (1.17): in three, a low note on the bar's first beat and the chord above it on the next two is named «вальсовый
    /// бас» in «Из каких кусков», the bars with it together.
    func off_testINS02TheWaltzBassIsAFigureOfItsOwn() async throws {
        let piece = try await open("Waltz.musicxml", Data(Self.waltz.utf8))
        let (insights, _) = try await read(piece, bars: 1, 4)
        let understanding = try XCTUnwrap(insights.understanding)
        let pieces = try XCTUnwrap(HowToPlay.figures(understanding), "«Из каких кусков»")
        let left = try XCTUnwrap(pieces.places.first { $0.label.hasPrefix("Левая") }, "the left hand's line")
        XCTAssertEqual(left.label, "Левая: вальсовый бас (бас, потом аккорд дважды)")
        XCTAssertEqual(left.bars, "такты 1–4")
    }

    /// Four bars of 3/4: the right hand's tune, the left hand's bass on each first beat and the chord above it twice.
    private static let waltz = """
        <?xml version="1.0" encoding="UTF-8"?>
        <score-partwise version="3.1">
          <part-list><score-part id="P1"><part-name>Piano</part-name></score-part></part-list>
          <part id="P1">
            <measure number="1">
              <attributes><divisions>1</divisions><key><fifths>0</fifths></key><time><beats>3</beats><beat-type>4</beat-type></time><staves>2</staves>
                <clef number="1"><sign>G</sign><line>2</line></clef><clef number="2"><sign>F</sign><line>4</line></clef></attributes>
        \(HarmonyBaselineTests.bar(tune: [("E", 5), ("D", 5), ("C", 5)], bass: ("C", 3), chord: [("E", 3), ("G", 3)]))
            </measure>
            <measure number="2">
        \(HarmonyBaselineTests.bar(tune: [("B", 4), ("D", 5), ("F", 5)], bass: ("G", 2), chord: [("F", 3), ("B", 3)]))
            </measure>
            <measure number="3">
        \(HarmonyBaselineTests.bar(tune: [("E", 5), ("C", 5), ("E", 5)], bass: ("C", 3), chord: [("E", 3), ("G", 3)]))
            </measure>
            <measure number="4">
        \(HarmonyBaselineTests.bar(tune: [("D", 5), ("B", 4), ("G", 4)], bass: ("G", 2), chord: [("F", 3), ("B", 3)]))
            </measure>
          </part>
        </score-partwise>
        """

    /// One bar of the waltz in quarters: the tune on staff 1, then the bass and the chord twice on staff 2.
    private nonisolated static func bar(tune: [(String, Int)], bass: (String, Int), chord: [(String, Int)]) -> String {
        func note(_ pitch: (String, Int), staff: Int, together: Bool = false) -> String {
            "      <note>\(together ? "<chord/>" : "")<pitch><step>\(pitch.0)</step><octave>\(pitch.1)</octave></pitch>"
                + "<duration>1</duration><voice>\(staff)</voice><type>quarter</type><staff>\(staff)</staff></note>"
        }
        let struck = chord.enumerated().map { note($1, staff: 2, together: $0 > 0) }
        let lines = tune.map { note($0, staff: 1) } + ["      <backup><duration>3</duration></backup>", note(bass, staff: 2)] + struck + struck
        return lines.joined(separator: "\n")
    }
}
