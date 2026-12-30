import XCTest

@testable import MotiffLab

/// The map of the piece under the finger (kit rules, «Карта пьесы»; PolkaMap): where the piece lies across it, how the finger holds the
/// frame, what is drawn on the notes' map, and the strip at the sheet's edge.
@MainActor
final class PolkaMapTests: XCTestCase {
    private let track = PolkaMapTrack(length: 1_000, across: 548, leading: 24, trailing: 24)

    func testThePieceLiesBetweenTheMapsEnds() {
        XCTAssertEqual(track.x(0), 24)
        XCTAssertEqual(track.x(1_000), 524)
        XCTAssertEqual(track.x(2_000), 524, "nothing is drawn past the end")
        XCTAssertEqual(track.at(274), 500, accuracy: 0.001)
        XCTAssertEqual(track.at(0), -48, accuracy: 0.001, "a finger past the end is where it is")
        XCTAssertEqual(track.length(of: 48), 96, accuracy: 0.001)
    }

    /// «Рамка берётся за то место, где коснулись, и не прыгает.»
    func testTheFrameIsTakenWhereItWasTouched() {
        let grip = PolkaGrip(at: 250, window: 200..<400, least: 96)
        XCTAssertTrue(grip.inside)
        XCTAssertEqual(grip.window(at: 250, width: 200, length: 1_000), 200..<400, "it does not jump")
        XCTAssertEqual(grip.window(at: 350, width: 200, length: 1_000), 300..<500)
        XCTAssertEqual(grip.window(at: -50, width: 200, length: 1_000), 0..<200, "whole at the ends")
        XCTAssertEqual(grip.window(at: 2_000, width: 200, length: 1_000), 800..<1_000)
    }

    /// A narrow frame is taken from a little beside it; touched farther off, it comes there by its middle.
    func testANarrowFrameHasAWidePlaceToTakeItAndATouchBesideBringsIt() {
        let near = PolkaGrip(at: 480, window: 500..<520, least: 96)
        XCTAssertTrue(near.inside)
        XCTAssertEqual(near.window(at: 480, width: 20, length: 1_000), 500..<520)
        let far = PolkaGrip(at: 700, window: 500..<520, least: 96)
        XCTAssertFalse(far.inside)
        XCTAssertEqual(far.window(at: 700, width: 20, length: 1_000), 690..<710)
    }

    /// The whole piece in view: the frame has nowhere to go.
    func testAFrameAsLongAsThePieceStays() {
        XCTAssertEqual(PolkaGrip(at: 500, window: 0..<1_000, least: 96).window(at: 900, width: 1_000, length: 1_000), 0..<1_000)
        XCTAssertEqual(PolkaGrip(at: 500, window: 0..<1_200, least: 96).window(at: 900, width: 1_200, length: 1_000), 0..<1_200)
    }

    // MARK: - The notes' map

    func testThePagesEndWhereTheNextBegins() {
        XCTAssertEqual(PolkaPieceMap.sections(pages: [0, 5_760, 11_520], end: 15_360).map(\.span), [0..<5_760, 5_760..<11_520, 11_520..<15_360])
        XCTAssertEqual(PolkaPieceMap.sections(pages: [0, 5_760, 5_760], end: 9_600).map(\.number), [1, 3], "a page with no music of its own has none")
        XCTAssertEqual(PolkaPieceMap.sections(pages: [0], end: 0), [], "the piece's end is not known yet")
    }

    /// NT-08: the number of a bar where each phrase but the first starts, then every ten past the last.
    func testTheBarsAreNumberedAtThePhrasesAndEveryTenAfterThem() async throws {
        let kit = try await OpenedKitSession.open()
        defer { kit.close() }
        let bars = (0..<45).map { BarBeats.Bar(number: $0, start: Double($0) * 1_920, end: Double($0 + 1) * 1_920, beat: 480, lead: 0) }
        let numbers = PolkaPieceMap.bars(bars, phrases: kit.units).map(\.number)
        XCTAssertEqual(numbers.prefix(kit.units.count - 1), kit.units.dropFirst().map(\.startBar)[...])
        let last = try XCTUnwrap(kit.units.map(\.end).max())
        XCTAssertEqual(Array(numbers.dropFirst(kit.units.count - 1)), [10, 20, 30, 40].filter { Double($0) * 1_920 > last })
        XCTAssertEqual(PolkaPieceMap.bars(bars, phrases: []).map(\.number), [10, 20, 30, 40])
    }

    /// NT-09: at the top for a cursor before what shows, at the foot for one after it.
    func testTheWayBackStandsWhereTheCursorIs() {
        XCTAssertTrue(PolkaCursorSign.isBefore(100, 1_920..<3_840))
        XCTAssertFalse(PolkaCursorSign.isBefore(5_000, 1_920..<3_840))
        XCTAssertFalse(PolkaCursorSign.isBefore(100, nil))
    }

    // MARK: - The strip at the sheet's edge

    func testTheStripShowsThePartOfTheSheetInView() {
        XCTAssertEqual(PolkaScrollWatch.place(offset: 300, room: 700, length: 2_000), .init(view: 300..<1_000, length: 2_000))
        XCTAssertEqual(PolkaScrollWatch.place(offset: 1_900, room: 700, length: 2_000), .init(view: 1_300..<2_000, length: 2_000), "pulled past the end")
        XCTAssertNil(PolkaScrollWatch.place(offset: 0, room: 700, length: 700), "nowhere to go")
    }

    /// At rest there is none, so it takes no touch.
    func testTheStripIsThereOnlyWhileTheSheetMoves() async {
        let scroll = UIScrollView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
        scroll.contentSize = CGSize(width: 100, height: 1_000)
        let watch = PolkaScrollWatch()
        watch.watch(scroll)
        XCTAssertNil(watch.place)
        scroll.contentOffset.y = 50
        XCTAssertEqual(watch.place, .init(view: 50..<150, length: 1_000))
        await until { watch.place == nil }
        XCTAssertNil(watch.place)
        watch.hold(true)
        watch.go(to: 200)
        XCTAssertEqual(scroll.contentOffset.y, 200)
        XCTAssertNotNil(watch.place)
    }

    /// A recording's strip is there at rest too, its thumb never too short to take, and goes from end to end with the sheet (ZV-01).
    func testTheStripThatStaysHasAThumbToTake() {
        let scroll = UIScrollView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
        let watch = PolkaScrollWatch(stays: true)
        watch.watch(scroll)
        scroll.contentSize = CGSize(width: 100, height: 1_000)
        XCTAssertEqual(watch.place, .init(view: 0..<100, length: 1_000), "from when it is laid out")

        let least = PolkaRecordMeasure.scrollThumb
        let end = PolkaScrollThumb(.init(view: 9_300..<10_000, length: 10_000), down: 700, least: least)
        XCTAssertEqual(end.height, least)
        XCTAssertEqual(end.top + end.height, 700, accuracy: 0.001)
        let start = PolkaScrollThumb(.init(view: 0..<700, length: 10_000), down: 700, least: least)
        XCTAssertEqual(start.top, 0)
        let beside = start.taken(at: 350)
        XCTAssertFalse(beside.inside)
        XCTAssertEqual(start.sheet(at: 350, beside), 4_650, accuracy: 0.001, "its middle comes to the finger")
        XCTAssertEqual(start.sheet(at: 9_000, beside), 9_300, accuracy: 0.001, "no further than the end")
        XCTAssertEqual(start.sheet(at: 20, start.taken(at: 20)), 0, accuracy: 0.001, "taken where it is, it does not jump")
    }
}
