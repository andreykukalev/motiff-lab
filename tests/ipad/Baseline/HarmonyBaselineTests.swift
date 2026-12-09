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

    /// INS-04: bars 1–4 of Für Elise move Am → E → Am; the row says the move with its steps and how often it is heard again,
    /// and its places in the piece's order, each by its role in the form with its bars small after it, never the selection
    /// itself; on every lens and «Гармония», not on «Как сыграть». More than eight: the first eight, the total said. A move
    /// heard nowhere else: one line and no place; fewer than two clear chords: no row. «Слушать подряд» hands the player
    /// the places in turn, the one sounding ringed, and pressed while they sound it is «Стоп».
    func testINS04WhereElseThisHarmonyIsHeard() async throws {
        XCTAssertEqual([russian["returns.title"], russian["returns.inTurn"], russian["circle.show"], russian["dna.stop"]],
                       ["Где ещё звучит эта гармония", "Слушать подряд", "Показать в нотах", "Стоп"])
        let elise = try await furElise()
        let (insights, selection) = try await read(elise, bars: 1, 4)
        let returns = try XCTUnwrap(insights.returnsShown, "bars 1–4 move Am → E → Am")
        XCTAssertEqual(returns.text, "Am → E → Am · T → D → T звучит ещё 6 раз.", "the chords as a move, its steps, how often")
        XCTAssertEqual(returns.places.map(\.label), ["Конец раздела A", "Начало раздела A", "Конец раздела A",
                                                     "Конец раздела C, перед возвращением A", "Начало раздела A", "Конец раздела A"],
                       "each place by its role in the form, in the piece's order")
        XCTAssertEqual(returns.places.first?.bars, "такты 17–21", "its bars small after it")
        XCTAssertEqual(returns.certainty, "inferred", "the chords are the app's reading, said so")
        XCTAssertFalse(returns.places.contains { $0.onset < selection.end && $0.end > selection.onset }, "never the selection itself")
        let lenses: [String?] = [nil, "harmony", HowToPlay.lens]
        let shownOn = lenses.map { lens -> Bool in
            if let lens { insights.show(lens: lens) } else { insights.filter(nil) }
            return insights.returnsShown == returns
        }
        XCTAssertEqual(shownOn, [true, true, false], "on every lens and «Гармония», not on «Как сыграть»")
        insights.filter(nil)
        XCTAssertNil(insights.understanding?.facts.first { $0.id == returns.id }, "a row of its own, not one of the facts")

        var asked: (places: [Range<Double>], stops: Int) = ([], 0)
        insights.placesInTurn = { asked.places = $0 }
        insights.placesInTurnStop = { asked.stops += 1 }
        insights.hearInTurn()
        XCTAssertEqual(asked.places.count, 6, "«Слушать подряд»: each place")
        XCTAssertEqual(asked.places.map(\.lowerBound), returns.places.map(\.onset), "in the piece's order")
        insights.inTurnChanged(4)
        XCTAssertEqual(insights.chosen?.place, 4, "the place sounding is ringed")
        insights.hearInTurn()
        XCTAssertEqual(asked.stops, 1, "pressed while they sound: «Стоп»")

        let fiveToEight = try await read(elise, bars: 5, 8)
        let many = try XCTUnwrap(fiveToEight.insights.returnsShown, "bars 5–8 move Am → E")
        XCTAssertEqual(many.text, "Am → E · T → D звучит ещё 12 раз; здесь первые 8.")
        XCTAssertEqual(many.places.count, 8, "eight at most")
        let nineToTwelve = try await read(elise, bars: 9, 12)
        XCTAssertNil(nineToTwelve.insights.returnsShown, "fewer than two clear chords in a row: no row")

        let bach = try XCTUnwrap(StarterPieces.all.first { $0.id == "bach-prelude-c" }, "Bach's prelude is in the app")
        let prelude = try await open(bach.file, try XCTUnwrap(bach.data))
        let once = try await read(prelude, bars: 1, 4)
        let nowhere = try XCTUnwrap(once.insights.returnsShown, "bars 1–4 move C → Dm → G7 → C")
        XCTAssertEqual(nowhere.text, "C → Dm → G7 → C · T → S → D → T: этот ход больше нигде не звучит.", "one honest line")
        XCTAssertEqual(nowhere.places, [], "no place, so no «Слушать подряд»")
    }

    /// INS-04, «Слушать подряд» (the plan lead's decision 2): each place once, a short pause, then the next, through the one
    /// player; a pause in the middle ends the run; on the score's workspace, a touch of the notes stops the run and its sound.
    func testINS04HeardInTurnEachPlaceOnceAndATouchOfTheNotesStopsIt() async throws {
        let places: [Range<Double>] = [1920..<5760, 7680..<11_520]
        let player = Player()
        players.append(player)
        let run = PlacesInTurn()
        run.start(places, on: player)
        XCTAssertEqual(player.loop, places[0], "the first place, played once")
        run.followed(state: .playing, loop: places[0], tick: 2160)
        run.followed(state: .stopped, loop: places[0], tick: 1920)
        XCTAssertEqual(run.current, 0, "heard through: a short pause first")
        XCTAssertEqual(PlacesInTurn.pause, .milliseconds(800))
        await until { run.current == 1 }
        let next = run.current
        let looped = player.loop
        XCTAssertEqual(next, 1, "then the next place")
        XCTAssertEqual(looped, places[1])
        run.followed(state: .playing, loop: places[1], tick: 7920)
        run.followed(state: .stopped, loop: places[1], tick: 9000)
        XCTAssertNil(run.current, "a pause in the middle is the player's: the run ends")

        let kit = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let piece = try await open(kit.fileName, kit.data, title: kit.title)
        let workspace = ScoreWorkspace(piece: piece)
        players.append(workspace.player)
        workspace.wire()
        await workspace.player.load(piece: piece.id)
        let ready = workspace.player.ready
        XCTAssertTrue(ready, "the sound loaded")
        workspace.hearInTurn(places)
        await until { workspace.player.state == .playing && workspace.player.tick > places[0].lowerBound + 240 }
        let sounding = workspace.insights.inTurn
        XCTAssertEqual(sounding, 0, "the first place sounds, the button reads «Стоп»")
        workspace.score.blankTapped?()
        await until { workspace.player.state == .stopped }
        try await Task.sleep(for: .milliseconds(300))
        let state = workspace.player.state
        let current = workspace.inTurn.current
        XCTAssertEqual(state, .stopped, "a touch of the notes stops the sound, not only the run")
        XCTAssertNil(current)
    }

    /// INS-02 (1.17): in three, a low note on the bar's first beat and the chord above it on the next two is named «вальсовый
    /// бас» in «Из каких кусков», the bars with it together.
    func testINS02TheWaltzBassIsAFigureOfItsOwn() async throws {
        let piece = try await open("Waltz.musicxml", Data(Self.waltz.utf8))
        let (insights, _) = try await read(piece, bars: 1, 4)
        let understanding = try XCTUnwrap(insights.understanding)
        let pieces = try XCTUnwrap(HowToPlay.figures(understanding), "«Из каких кусков»")
        let left = try XCTUnwrap(pieces.places.first { $0.label.hasPrefix("Левая") }, "the left hand's line")
        XCTAssertEqual(left.label, "Левая: вальсовый бас (бас, потом аккорд дважды)")
        XCTAssertEqual(left.bars, "такты 1–4")
    }

    /// MAP-01 and MAP-03 (1.17): Für Elise's «Ходы гармонии» say the secondary dominant of section C as the dominant of the
    /// chord it leads to, «A7 → Dm · D к iv», and so does the memo's «Гармония:».
    func testMAP01AndMAP03ASecondaryDominantIsSaidAsTheDOfItsChord() async throws {
        let elise = try await furElise()
        let answer = await DnaMap.read(piece: elise.id)
        let map = try XCTUnwrap(answer, "music-core's map of Für Elise")
        XCTAssertEqual(map.progressions.map(\.line),
                       ["Раздел A стоит на Am → E → Am · T → D → T · 6 раз, ещё в C", "В разделе C: A7 → Dm · D к iv · 2 раза"])
        let memo = PieceMemo(map: map, text: russian)
        XCTAssertEqual(russian.format("map.memoProgressions", memo.progressions.joined(separator: "; ")),
                       "Гармония: Am → E → Am (T → D → T); A7 → Dm (D к iv)")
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
