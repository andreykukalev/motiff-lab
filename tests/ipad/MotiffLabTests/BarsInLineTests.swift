import XCTest

@testable import MotiffLab

/// «Тактов в строке» and «Такты» (1.28, brief 4.2.7): the lines chosen are the piece's own and kept with it, a number at
/// which the notes would run together is not offered, and what 1.27 kept of the notes' size and spacing becomes the piece's.
final class BarsInLineTests: FacadeFixturesCase {
    private var piece: OpenPiece!

    override func setUp() async throws {
        let example = try XCTUnwrap(OpenPiece.example)
        piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en").get()
    }

    override func tearDown() async throws {
        if let piece { MusicCore.close(piece: piece.id) }
    }

    /// How many bars each line has.
    private func bars(_ pages: [String]) -> [Int] {
        pages.flatMap { $0.components(separatedBy: "class=\"system\"").dropFirst().map { $0.components(separatedBy: "class=\"measure\"").count - 1 } }
    }

    private func engraved(_ id: Int32) async throws -> [String] {
        try await MusicCore.run { Engraver.engrave(piece: id, title: "") }.get().pages
    }

    private func width(_ pages: [String]) throws -> Double {
        try Double(XCTUnwrap(ReferenceEngraving.viewBox(XCTUnwrap(pages.first))).width)
    }

    private func saved(_ id: Int32) throws -> [String: Any] {
        try XCTUnwrap(facadeObject(MusicCore.call(piece: id, "project.save", nil)))
    }

    private func opened(_ file: [String: Any]) async throws -> OpenPiece {
        try await OpenPiece.open(fileName: "again.motiff.json", data: JSONSerialization.data(withJSONObject: file), language: "en").get()
    }

    /// Eight bars a line of Für Elise would run its notes together; every smaller number is there to choose.
    func testANumberAtWhichTheNotesRunTogetherIsNotOffered() async {
        let id = piece.id
        let numbers = await MusicCore.run { PieceLayout.numbers(piece: id, title: "", language: "en") }
        XCTAssertEqual(numbers.map(\.bars), [2, 3, 4, 5, 6, 8])
        XCTAssertEqual(numbers.map(\.fits), [true, true, true, true, true, false])
    }

    /// Each number: as many bars in every line but the first, which has the pickup too, and the last; the fewer, the larger
    /// the notes; opened again the piece stands on them.
    func testEveryLineHasTheNumberChosenAndKeepsIt() async throws {
        var widths: [Double] = []
        for number in [2, 4, 6] {
            let set = await PieceCore(piece: piece.id).setLines(["choice": "bars", "barsInLine": number]).value
            XCTAssertEqual(set?.barsInLine, number)
            let pages = try await engraved(piece.id)
            let lines = bars(pages)
            XCTAssertEqual(lines.first, number + 1, "the pickup is in the first line")
            XCTAssertEqual(Set(lines.dropFirst().dropLast()), [number])
            XCTAssertEqual(lines.reduce(0, +), 106, "every bar, once")
            widths.append(try width(pages))
            let again = try await opened(saved(piece.id))
            defer { MusicCore.close(piece: again.id) }
            XCTAssertEqual(bars(again.pages), lines, "opened again")
        }
        XCTAssertLessThan(widths[0], widths[1], "a line of fewer bars is as wide as the screen, so its notes are larger")
        XCTAssertLessThan(widths[1], widths[2])
        XCTAssertEqual(reported, [])
    }

    /// «Плотные» moves the bars' lines alone, on the same page and the same lines, and stays with the piece.
    func testDenseBarsChangeOnlyHowWideTheyAre() async throws {
        _ = await PieceCore(piece: piece.id).setLines(["choice": "bars", "barsInLine": 4]).value
        let even = try await engraved(piece.id)
        _ = await PieceCore(piece: piece.id).setLines(["spacing": "dense"]).value
        let dense = try await engraved(piece.id)
        XCTAssertEqual(bars(dense), bars(even))
        XCTAssertEqual(try width(dense), try width(even))
        XCTAssertNotEqual(dense, even)
        let again = try await opened(saved(piece.id))
        defer { MusicCore.close(piece: again.id) }
        XCTAssertEqual(PieceCore(piece: again.id).linesHere()?.spacing, .dense)
    }

    /// The bars are as even as the notes let them be on the page, a step at a time; the page is as wide for «Плотные».
    func testTheBarsAreAsEvenAsTheNotesAllow() {
        func widths(even: Double) -> LineWidths {
            LineWidths(dense: BarWidths.Lines(natural: 1000, least: 900), even: BarWidths.Lines(natural: 1200, least: even))
        }
        let lines = LinesAnswer(choice: .bars, barsInLine: 4, starts: [1, 5], pages: [], settled: false, now: false)
        XCTAssertEqual(PieceSheet(lines, measured: widths(even: 950)).width, 1300, "as the middle line stands by itself")
        XCTAssertEqual(PieceSheet(lines, measured: widths(even: 1300)).width, 1400, "room for bars half as even")
        XCTAssertEqual(PieceSheet(lines, measured: widths(even: 9000)).width, PieceSheet.widest)
        let sheet = PieceSheet(lines, measured: widths(even: 1300))
        XCTAssertEqual(sheet.evenness(of: widths(even: 1100)), 1)
        XCTAssertEqual(sheet.evenness(of: widths(even: 1300)), 0.5)
        XCTAssertEqual(sheet.evenness(of: widths(even: 9000)), 0)
        XCTAssertTrue(PieceSheet.holds(least: 1800))
        XCTAssertFalse(PieceSheet.holds(least: 1801))
    }

    func testTheNearestNumberIsOneThatFitsAndOfTwoTheSmaller() {
        let numbers = [2, 3, 4, 5, 6, 8].map { PieceLayout.Number(bars: $0, fits: $0 < 6) }
        XCTAssertEqual(PieceLayout.nearest(to: 3.4, of: numbers), 3)
        XCTAssertEqual(PieceLayout.nearest(to: 3.5, of: numbers), 3)
        XCTAssertEqual(PieceLayout.nearest(to: 7, of: numbers), 5, "six would run together")
        XCTAssertNil(PieceLayout.nearest(to: 4, of: []))
    }

    /// A piece 1.27 kept at 150 % of «Размер нот»: the number of bars in a line nearest to what it showed, once.
    func testTheFormerSizeBecomesTheNearestNumber() async throws {
        // On a page across the screen's width, whatever this iPad had: a page whole upright was wider (`FormerView.stretch`).
        let defaults = UserDefaults.standard, whole = defaults.object(forKey: FormerView.wholeKey)
        defaults.set(false, forKey: FormerView.wholeKey)
        defer { defaults.set(whole, forKey: FormerView.wholeKey) }
        var file = try saved(piece.id)
        file["version"] = 26
        var workspace = try XCTUnwrap(file["workspace"] as? [String: Any])
        workspace["largerNotes"] = 5
        file["workspace"] = workspace
        var notes = try XCTUnwrap(file["notes"] as? [[String: Any]])
        notes[0]["layout"] = nil
        file["notes"] = notes
        let before = try await opened(file)
        defer { MusicCore.close(piece: before.id) }
        let kept = try XCTUnwrap(PieceCore(piece: before.id).linesHere())
        XCTAssertEqual(kept.choice, .bars)
        XCTAssertEqual(kept.barsInLine, 4, "106 bars in 29 lines, 3.7 in each")
        XCTAssertNil(kept.former, "the size is a number of bars now")
        XCTAssertEqual(Set(bars(before.pages).dropFirst().dropLast()), [4])
    }

    /// The device's «Плотность» of 1.27, kept once for the pieces of then, and whether a page stood whole upright.
    @MainActor
    func testTheFormerViewIsKeptOnce() throws {
        let suite = "bars-in-line-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertEqual(FormerView.saved(in: defaults), FormerView())
        PageViewSettings(portraitSize: .page).keep(in: defaults)
        FormerView.keep(in: defaults)
        XCTAssertNil(defaults.string(forKey: FormerView.spacingKey), "never chosen: nothing to keep")
        XCTAssertGreaterThan(FormerView.saved(in: defaults).stretch, 1.05)
        defaults.set([FormerView.setting: "off"], forKey: DeviceSettings.storeKey)
        PageViewSettings(portraitSize: .width).keep(in: defaults)
        FormerView.keep(in: defaults)
        XCTAssertEqual(FormerView.saved(in: defaults).spacing, .dense)
        XCTAssertGreaterThan(FormerView.saved(in: defaults).stretch, 1.05, "chosen since: not how the pieces of then stood")
        defaults.set([FormerView.setting: "on"], forKey: DeviceSettings.storeKey)
        FormerView.keep(in: defaults)
        XCTAssertEqual(FormerView.saved(in: defaults).spacing, .dense, "once")
    }

    /// How much wider the page of 1.27 was for its height with a page whole, upright, however the iPad is held.
    func testTheFormerPageWasOfTheScreensShape() {
        XCTAssertEqual(FormerView.stretch(screen: CGSize(width: 834, height: 1194), safeArea: 44), 1.286, accuracy: 0.001)
        XCTAssertEqual(FormerView.stretch(screen: CGSize(width: 1194, height: 834), safeArea: 44), 1.286, accuracy: 0.001)
        XCTAssertEqual(FormerView.stretch(screen: CGSize(width: 400, height: 1400), safeArea: 44), 1, "never narrower than across the width")
    }

    /// Notes read from a PDF by 1.27, at 130 % and a page whole: the lines are those of the wider page, and stay, the size told
    /// from then on for a page across the width.
    func testTheLinesOfAWholePageOfBeforeAreKept() async throws {
        var shown: [[Int]] = [], sizes: [Int?] = []
        for stretch in [1, 1.286] {
            let id = try await readBefore()
            defer { MusicCore.close(piece: id) }
            let former = FormerView(spacing: .dense, stretch: stretch)
            let lines = try await MusicCore.run { Engraver.engrave(piece: id, title: "", former: former) }.get().pages
            let later = try await engraved(id)
            XCTAssertEqual(bars(lines), bars(later))
            shown.append(bars(lines))
            sizes.append(PieceCore(piece: id).linesHere()?.former)
        }
        XCTAssertGreaterThan(shown[0].count, shown[1].count, "a wider page has fewer lines")
        XCTAssertEqual(sizes, [130, nil], "as good as the usual size")
    }

    /// A piece whose notes 1.27 read from its PDF, kept at 130 %; its number in music-core.
    private func readBefore() async throws -> Int32 {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("backend/Unit/MotiffLab.MusicCore.Tests/Import/Vector/Fixtures/fur-elise-a4.pdf")
        let printed = try await OpenPiece.open(fileName: "printed.pdf", data: Data(contentsOf: url), language: "en").get()
        defer { MusicCore.close(piece: printed.id) }
        let example = try XCTUnwrap(OpenPiece.example)
        _ = MusicCore.call(piece: printed.id, "document.read", facadeRequest([
            "musicXml": example.data.base64EncodedString(), "engine": "vector 1", "pages": 3, "now": "2026-12-25T10:00:00Z",
        ]))
        var file = try saved(printed.id)
        file["version"] = 26
        var workspace = try XCTUnwrap(file["workspace"] as? [String: Any])
        workspace["largerNotes"] = 3
        file["workspace"] = workspace
        var notes = try XCTUnwrap(file["notes"] as? [[String: Any]])
        notes[0]["layout"] = nil
        file["notes"] = notes
        let answer = MusicCore.open(fileName: "again.motiff.json", data: try JSONSerialization.data(withJSONObject: file), request: "{}")
        let id = try XCTUnwrap((facadeObject(answer)?["piece"] as? NSNumber)?.int32Value)
        XCTAssertEqual(PieceCore(piece: id).linesHere()?.choice, .now)
        return id
    }
}

/// The place in view through choices made one after another (E-lines-10).
@MainActor
final class KeptPlaceTests: XCTestCase {
    private let kept = KeptPlace<Int>()
    private var view = 7
    private var log: [String] = []

    private func choose(_ name: String, changes: Bool = true) async {
        await kept.keep({ self.view }, after: {
            await Task.yield()
            self.log.append(name)
            return changes
        }, engrave: {
            self.view = 1
            await Task.yield()
            self.log.append("laid out")
        }, show: { self.view = $0 })
    }

    func testTwoQuickChoicesComeBackToThePlaceOfBeforeTheFirst() async {
        let two = Task { await choose("2") }, three = Task { await choose("3") }
        await two.value
        await three.value
        XCTAssertEqual(log, ["2", "3", "laid out"], "in turn, and only the last is laid out")
        XCTAssertEqual(view, 7)
    }

    func testAChangeIsLaidOutThoughTheOneAfterChangedNothing() async {
        let four = Task { await choose("4") }, again = Task { await choose("4 again", changes: false) }
        await four.value
        await again.value
        XCTAssertEqual(log, ["4", "4 again", "laid out"])
        XCTAssertEqual(view, 7)
    }

    func testTheNextChoiceComesBackToThePlaceOfThen() async {
        await choose("5")
        view = 9
        await choose("5 again", changes: false)
        XCTAssertEqual(log, ["5", "laid out", "5 again"], "nothing changed, nothing is laid out")
        await choose("6")
        XCTAssertEqual(view, 9)
    }
}

/// The list «Тактов в строке» in «Ещё» (canvas NE-31).
@MainActor
final class PolkaLinesChoiceTests: XCTestCase {
    private let text = UIText(language: "ru")

    private func options(_ answer: LinesAnswer, _ numbers: [PieceLayout.Number] = []) -> [PolkaListOption<LinesChoice>] {
        PolkaLinesChoice.options(answer, numbers: numbers, text: text)
    }

    private func answer(_ choice: LinesAnswer.Choice = .usual, bars: Int? = nil, source: LinesAnswer.Source? = nil, from: LinesAnswer.Paper? = nil,
                        now: Bool = false, usual: LinesAnswer.Bars? = nil) -> LinesAnswer {
        LinesAnswer(choice: choice, barsInLine: bars, starts: [], pages: [], settled: true, source: source, from: from, now: now, usual: usual)
    }

    func testTheListHoldsWhatThePieceHasInTheCanvasOrder() {
        let numbers = [2, 3, 4, 5, 6, 8].map { PieceLayout.Number(bars: $0, fits: $0 < 8) }
        let all = options(answer(.now, source: .ready, from: .pdf, now: true, usual: .init(least: 6, most: 7)), numbers)
        XCTAssertEqual(all.map(\.title), ["Как сейчас", "Как в PDF", "Обычно", "2", "3", "4", "5", "6", "8"])
        XCTAssertEqual(all.prefix(3).map(\.detail), ["строки, с которыми пьеса жила до обновления", "строки и страницы вашего PDF", "6–7 тактов"])
        XCTAssertEqual(all.filter { $0.unavailable != nil }.map(\.title), ["8"])
        XCTAssertEqual(all.last?.unavailable, "ноты слипнутся")
        XCTAssertEqual(all[3].spoken, "2 такта")
        XCTAssertEqual(options(answer(usual: .init(least: 4, most: 4)), numbers).map(\.title).first, "Обычно", "a piece of 1.28 with no paper")
        XCTAssertEqual(options(answer(usual: .init(least: 4, most: 4)), numbers).first?.detail, "4 такта")
    }

    func testThePapersLinesArePaleWhenTheyWereNotReadAndNotThereBefore() {
        XCTAssertEqual(options(answer(source: .unread, from: .pdf)).first?.unavailable, "строки PDF не прочитались")
        XCTAssertEqual(options(answer(source: .toRead, from: .pdf)).map(\.title), ["Обычно"])
        XCTAssertEqual(options(answer(source: .ready, from: .musicXml)).first?.title, "Как в файле")
    }

    /// Until the notes are measured the number that stands is still named on the closed list.
    func testTheNumberThatStandsIsThereBeforeTheNotesAreMeasured() {
        XCTAssertEqual(options(answer(.bars, bars: 4)).map(\.value), [.usual, .bars(4)])
    }

    /// The list hangs under its button, their ends together, and is moved up as far as the screen's foot needs.
    func testTheListStandsUnderItsButtonAndWithinTheScreen() {
        let button = CGRect(x: 700, y: 200, width: 210, height: 44), room = CGSize(width: 1194, height: 834)
        XCTAssertEqual(PolkaListLayer.place(under: button, size: CGSize(width: 318, height: 420), room: room), CGPoint(x: 592, y: 244 + PolkaSpace.xs))
        let low = PolkaListLayer.place(under: button.offsetBy(dx: 0, dy: 400), size: CGSize(width: 318, height: 420), room: room)
        XCTAssertEqual(low.y, 834 - 420 - PolkaSpace.sm)
        XCTAssertEqual(PolkaListLayer.place(under: CGRect(x: 10, y: 0, width: 210, height: 44), size: CGSize(width: 318, height: 900), room: room),
                       CGPoint(x: PolkaSpace.sm, y: PolkaSpace.sm))
    }
}
