import UIKit
import XCTest

@testable import MotiffLab

/// «Вся пьеса» (PolkaWholePiece): where a stretch, the sound and a touch lie in the piece drawn small, its columns and its
/// size, what is said of its marks, and the piece drawn on the iPad itself.
@MainActor
final class PolkaWholePieceTests: XCTestCase {
    /// Four bars of 100 ticks, two on a line, each 50 wide and 20 high with a note at its start and its middle.
    private let bars = PolkaWholeBars(bars: (0..<4).map { index in
        let tick = Double(index) * 100, left = Double(index % 2) * 50, top = Double(index / 2) * 100 + 40
        return PolkaWholeBars.Bar(tick: tick, end: tick + 100, line: index / 2, frame: CGRect(x: left, y: top, width: 50, height: 20),
                                  above: top - 5, below: top + 25,
                                  times: [.init(tick: tick, x: left + 10), .init(tick: tick + 50, x: left + 30), .init(tick: tick + 100, x: left + 50)])
    })

    private func phrase(_ number: Int, _ name: String, _ ticks: Range<Double>) throws -> PhraseUnit {
        var unit = try XCTUnwrap(PiecePhrases(answer: KitPiece.phrasesAnswer(ends: [1920]))?.units.first)
        (unit.number, unit.name, unit.onset, unit.end) = (number, name, ticks.lowerBound, ticks.upperBound)
        return unit
    }

    // MARK: - Where things lie

    func testAStretchGoesLineByLineToTheBarlines() {
        let runs = bars.runs(of: 100..<300)
        XCTAssertEqual(runs.map(\.frame), [CGRect(x: 50, y: 40, width: 50, height: 20), CGRect(x: 0, y: 140, width: 50, height: 20)])
        XCTAssertEqual(runs.map(\.opens), [true, false])
        XCTAssertEqual(runs.map(\.closes), [false, true])
        XCTAssertEqual(runs[0].above, 35)
        XCTAssertEqual(runs[1].below, 165)
        XCTAssertEqual(bars.runs(of: 400..<500), [])
    }

    func testAStretchInsideABarStartsAndEndsAtItsNotes() {
        let runs = bars.runs(of: 50..<150)
        XCTAssertEqual(runs.map(\.frame), [CGRect(x: 30, y: 40, width: 50, height: 20)])
    }

    func testTheSoundGoesFromNoteToNoteAndToTheBarline() throws {
        let bar = try XCTUnwrap(bars.bar(at: 120))
        XCTAssertEqual(bar.tick, 100)
        XCTAssertEqual(bar.x(of: 100), 60)
        XCTAssertEqual(bar.x(of: 125), 70)
        XCTAssertEqual(bar.x(of: 175), 90)
        XCTAssertEqual(bars.bar(at: 400)?.tick, 300, "at the piece's end it stands in its last bar")
        XCTAssertNil(PolkaWholeBars(bars: []).bar(at: 0))
    }

    func testTheSoundMovesInABarWithoutNotesToo() {
        let rests = PolkaWholeBars.Bar(tick: 100, end: 200, line: 0, frame: CGRect(x: 50, y: 0, width: 50, height: 20), above: 0, below: 20,
                                       times: [.init(tick: 100, x: 50), .init(tick: 200, x: 100)])
        XCTAssertEqual([100, 150, 200].map(rests.x(of:)), [50, 75, 100])
    }

    func testATouchFindsItsBarAndTheMarginNone() {
        func bar(_ x: Double, _ y: Double) -> Double? { bars.bar(under: CGPoint(x: x, y: y), reach: 8, across: 0...100)?.tick }
        XCTAssertEqual(bar(60, 50), 100)
        XCTAssertEqual(bar(10, 130), 200, "its noteheads and a little over them are the bar")
        XCTAssertNil(bar(10, 100), "between the lines")
        XCTAssertNil(bar(120, 50), "beside the lines")
        XCTAssertNil(bars.bar(under: CGPoint(x: 10, y: 50), reach: 8, across: 12...88), "on the paper of the side, a bar's staves too")
    }

    func testThePapersLeastMarginGoesOnIntoThePicture() {
        XCTAssertEqual(PolkaWholePiece.touched(600, margin: PolkaSize.paperMargin - 12), 12...588)
        XCTAssertEqual(PolkaWholePiece.touched(600, margin: PolkaSize.paperMargin + 12), 0...600, "a wider margin is paper enough")
        XCTAssertEqual(PolkaWholePiece.touched(600, margin: PolkaSize.paperMargin - 12, fit: 0.5), 24...576, "in a picture shown half as large")
    }

    func testTheSheetsActionDoesWhatTheMarginDoes() {
        XCTAssertEqual(PolkaWholePiece.panels(away: false), .hidePanels)
        XCTAssertEqual(PolkaWholePiece.panels(away: true), .showPanels)
    }

    func testALineIsScrolledToWhereItStands() {
        XCTAssertEqual(bars.lines, [CGRect(x: 0, y: 40, width: 100, height: 20), CGRect(x: 0, y: 140, width: 100, height: 20)])
    }

    // MARK: - The columns and the size

    func testTurningTheIpadChangesTheColumnsAlone() {
        let across = PolkaWholePicture.Sheet(landscape: true, screen: CGSize(width: 1194, height: 834))
        let upright = PolkaWholePicture.Sheet(landscape: false, screen: CGSize(width: 834, height: 1194))
        XCTAssertEqual([across.columns, upright.columns], [3, 2])
        XCTAssertEqual(across.page, upright.page)
        XCTAssertEqual(across.page, 834 * 0.36, accuracy: 0.001)
    }

    func testBesideAPanelThePictureIsSmallerAsAWhole() {
        XCTAssertEqual(PolkaWholePiece.fit(900, room: 1100), 1, "never larger than the notes' small size")
        XCTAssertEqual(PolkaWholePiece.fit(900, room: 450), 0.5)
    }

    // MARK: - The marks

    func testAPhraseHasItsNameItsNumberOrNothingByTheRoom() throws {
        let theme = try phrase(3, "тема", 0..<200)
        let wide: (String) -> CGFloat = { CGFloat($0.count) * 10 }
        XCTAssertEqual(PolkaWholeMarks.name(of: theme, room: 40, width: wide), "тема")
        XCTAssertEqual(PolkaWholeMarks.name(of: theme, room: 39, width: wide), "3")
        XCTAssertNil(PolkaWholeMarks.name(of: theme, room: 9, width: wide))
        XCTAssertEqual(PolkaWholeMarks.name(of: try phrase(4, "", 0..<200), room: 40, width: wide), "4")
    }

    func testTheLegendExplainsOnlyWhatIsThere() throws {
        XCTAssertEqual(PolkaWholeMarks().kinds, [])
        XCTAssertEqual(PolkaWholeMarks(place: 0..<100).kinds, [.place])
        XCTAssertEqual(PolkaWholeMarks(phrases: [try phrase(1, "", 0..<200)], place: 0..<100, worked: [0..<100]).kinds, [.phrases, .place, .worked])
    }

    func testVoiceOverSaysWhatABarHolds() throws {
        let text = UIText(language: "ru")
        let marks = PolkaWholeMarks(phrases: [try phrase(2, "тема", 100..<300)], place: 100..<200, worked: [0..<200], hidden: 300..<400)
        XCTAssertEqual(marks.words(of: 0..<100, beats: BarBeats(), text), "здесь вы уже работали")
        let second = marks.words(of: 100..<200, beats: BarBeats(), text)
        XCTAssertTrue(second.hasPrefix("Фраза 2, тема"), second)
        XCTAssertTrue(second.hasSuffix("выбранное место, здесь вы уже работали"), second)
        XCTAssertEqual(marks.words(of: 300..<400, beats: BarBeats(), text), "Ноты спрятаны")
    }

    /// #1361: a number printed at a line's start or over an ending is read whole: the phrase's name stands past it and before the next.
    func testAPhrasesNameStandsPastTheNumbersOnItsBracket() {
        func room(_ numbers: [ClosedRange<Double>]) -> ClosedRange<CGFloat> {
            PolkaWholeMarks.room(on: CGRect(x: 10, y: 0, width: 190, height: 4), past: numbers.map { CGRect(x: $0.lowerBound, y: 0, width: $0.upperBound - $0.lowerBound, height: 8) }, gap: 4, least: 60)
        }
        XCTAssertEqual(room([]), 10...200)
        XCTAssertEqual(room([8...20]), 24...200, "past the bar's number at the start")
        XCTAssertEqual(room([120...130, 8...20]), 24...116, "and before the ending's")
        XCTAssertEqual(room([8...20, 40...50]), 54...200, "past a short gap between two of them")
        XCTAssertEqual(room([300...310]), 10...200, "another line's is not in the way")
        XCTAssertEqual(room([0...220]), 224...224, "no room at all")
    }

    func testThePagesNumbersAreReadAsRects() {
        XCTAssertEqual(PolkaWholeBars.rects([["left": 1, "top": 2, "right": 11, "bottom": 8], ["left": 1]]), [CGRect(x: 1, y: 2, width: 10, height: 6)])
        XCTAssertEqual(PolkaWholeBars.rects(nil), [])
    }

    /// BP-13: the places named and the musician's colours are in the piece small too, an earlier app's colours as well.
    func testNamedPlacesAndColoursAreToldAndExplained() {
        let text = UIText(language: "ru")
        let marks = PolkaWholeMarks(named: [PlaceNameSign(id: "a", place: 100..<200, name: "поворот", spoken: "поворот, такт 2")],
                                    coloured: [HighlightMark(id: "b", onset: 100, end: 300, firstBar: 2, lastBar: 3, colour: "ochre")])
        XCTAssertEqual(marks.kinds, [.named, .coloured])
        XCTAssertEqual(marks.words(of: 100..<200, beats: BarBeats(), text), "поворот, такт 2, ваша закраска")
        XCTAssertEqual(marks.words(of: 200..<300, beats: BarBeats(), text), "ваша закраска")
        XCTAssertEqual(["ochre", "carmine", "blue"].map { HighlightInk(kept: $0) }, [.amber, .pink, .blue])
        XCTAssertNil(HighlightInk(kept: "gold"))
    }

    // MARK: - On the iPad

    /// The score's page on the screen with the piece's pages shown, as «Вся пьеса» finds it.
    private func pages(of piece: OpenPiece) async throws -> (page: ScorePage, window: UIWindow) {
        let shown = try await ScorePageOnScreen.offering(.wholePicture)
        let timemap = try JSONSerialization.jsonObject(with: Data(piece.timemap.utf8))
        _ = try await shown.page.call(.show, ["pages": piece.pages, "timemap": timemap])
        return shown
    }

    private func key(_ piece: OpenPiece, landscape: Bool = true, hidden: Set<String> = []) -> PolkaWholePicture.Key {
        .init(piece: piece.id, layout: 1, sheet: .init(landscape: landscape, screen: CGSize(width: 1194, height: 834)), hidden: hidden)
    }

    /// #1353: the lines are those of the notes, whichever way the iPad stands.
    func testThePieceIsDrawnOnItsOwnLinesWithEveryBar() async throws {
        let kit = try await OpenedKitSession.open()
        defer { kit.close() }
        let shown = try await pages(of: kit.session.piece)
        let picture = PolkaWholePicture()
        await picture.make(key(kit.session.piece), page: shown.page)
        let drawn = try XCTUnwrap(picture.drawn)
        XCTAssertFalse(picture.failed)
        XCTAssertEqual(drawn.image.size.width / drawn.image.size.height, drawn.size.width / drawn.size.height, accuracy: 0.01)
        XCTAssertEqual(drawn.bars.bars.map(\.tick), kit.session.player.barNumbers.map(\.start), "every bar, where the sound has it")
        await picture.make(key(kit.session.piece), page: kit.session.score.scorePage)
        XCTAssertTrue(picture.drawn?.image === drawn.image, "asked again for the same, it is the same picture")
        XCTAssertEqual(drawn.bars.runs(of: kit.units[1].onset..<kit.units[1].end).first?.opens, true)
        XCTAssertEqual(try ink(atTheEdgeOf: drawn), 0, "no brace and no bar's number is cut at the picture's edge (E-whole-13)")

        XCTAssertGreaterThanOrEqual(drawn.bars.bars.map(\.above).min() ?? 0, PolkaSpace.md + PolkaSpace.lg, "a phrase's name on the first line's bracket is whole")

        let frames = try await shown.page.call(.frames) as? [[String: Any]] ?? []
        await picture.make(key(kit.session.piece, landscape: false), page: shown.page)
        withExtendedLifetime(shown.window) {}
        let upright = try XCTUnwrap(picture.drawn)
        XCTAssertEqual(upright.bars.bars.map(\.line), drawn.bars.bars.map(\.line), "the same lines")
        XCTAssertEqual(upright.bars.bars.map(\.line), frames.compactMap { ($0["line"] as? NSNumber)?.intValue }, "which are the notes'")
        XCTAssertLessThan(upright.size.width, drawn.size.width)
    }

    /// How much ink there is in the first point across of a picture, all the way down.
    private func ink(atTheEdgeOf drawn: PolkaWholePicture.Drawn) throws -> Int {
        let picture = try XCTUnwrap(drawn.image.cgImage)
        let edge = max(1, picture.width / Int(drawn.size.width))
        let context = try XCTUnwrap(CGContext(data: nil, width: edge, height: picture.height, bitsPerComponent: 8, bytesPerRow: edge * 4,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(picture, in: CGRect(x: 0, y: 0, width: picture.width, height: picture.height))
        let pixels = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
        return (0..<edge * picture.height).reduce(0) { $0 + Int(pixels[$1 * 4 + 3]) }
    }

    /// How the notes go out of the picture is tests/pages/whole-piece.mjs'.
    func testAPictureWithNotesHiddenSinceIsNotShown() async throws {
        let kit = try await OpenedKitSession.open(sound: false)
        defer { kit.close() }
        let shown = try await pages(of: kit.session.piece)
        let picture = PolkaWholePicture()
        await picture.make(key(kit.session.piece), page: shown.page)
        XCTAssertNotNil(picture.shown(hiding: []))
        XCTAssertNil(picture.shown(hiding: ["a"]), "the notes in it are hidden now")
        await picture.make(key(kit.session.piece, hidden: ["a", "b"]), page: shown.page)
        withExtendedLifetime(shown.window) {}
        XCTAssertNotNil(picture.shown(hiding: ["a", "b"]))
        XCTAssertNotNil(picture.shown(hiding: ["a"]), "a hint gave one back: the picture stays until the next one")
        XCTAssertNil(picture.shown(hiding: ["c"]))
    }

    func testTheWayBackStopsTheSound() async throws {
        let kit = try await OpenedKitSession.open()
        defer { kit.close() }
        let beside = PolkaPlacesBeside(.whole), player = kit.session.player
        player.toggle()
        await until { player.state == .playing }
        XCTAssertEqual(player.state, .playing)
        beside.leave(in: kit.session)
        XCTAssertNil(beside.shown)
        // The transport is the engine's to tell.
        await until { player.state != .playing }
        XCTAssertNotEqual(player.state, .playing)
        PolkaPlacesBeside(.whole).leave(in: kit.session)
        await until(0.3) { player.state == .playing }
        XCTAssertNotEqual(player.state, .playing, "what does not play does not start")
    }

    func testAPageThatDrawsNothingIsToldAsAFailure() async throws {
        let kit = try await OpenedKitSession.open(sound: false)
        defer { kit.close() }
        let picture = PolkaWholePicture()
        await picture.make(key(kit.session.piece), page: kit.session.score.scorePage)
        XCTAssertNil(picture.drawn)
        XCTAssertTrue(picture.failed)
    }

    func testTheWholePieceStandsOverTheNotesUntilAnAnswerShowsAPlace() async throws {
        let kit = try await OpenedKitSession.open()
        defer { kit.close() }
        let beside = PolkaPlacesBeside()
        kit.session.tools.acts.beside = beside
        beside.showWhole(in: kit.session)
        XCTAssertEqual(beside.shown, .whole)
        let player = kit.session.player
        player.toggle()
        await until { player.state == .playing }
        PolkaPieceAssistant(kit.session).show(BarSpan(1, 2))
        XCTAssertNil(beside.shown)
        await until { player.state != .playing }
        XCTAssertNotEqual(player.state, .playing, "its sound stops, as by the ×")
    }
}
