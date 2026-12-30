import Combine
import SwiftUI
import XCTest

@testable import MotiffLab

/// The one motion of a piece screen's parts (behavior.md, part 10, «Движение»; canvas TL-04): the notes laid out once under their
/// picture, everything gone together, back half-way from where it is, and at once with «Уменьшение движения».
@MainActor
final class PolkaFrameMotionTests: XCTestCase {
    private typealias Shape = PolkaFrameMotion.Shape
    private static let closed = Shape(room: .init(), panel: false, bars: true)
    private static let open = Shape(room: .init(beside: true), panel: true, bars: true)
    private static let away = Shape(room: .init(), panel: false, bars: false, raised: true)
    private static let whole = Shape(room: .init(filled: true), panel: false, bars: false)

    private let motion = PolkaFrameMotion()
    private let notes = Notes()
    private var window: UIWindow?
    /// The rooms whose picture was taken, nil: on the way; and the last picture.
    private var pictures: [PolkaFrameMotion.Room?] = []
    private var picture = UIView()

    /// Of the app's scene and seen, so that what moves takes its time.
    override func setUp() async throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: PolkaCarriedContent(
            motion: motion, room: CGSize(width: 300, height: 300), safeTop: 0, ground: .clear, content: Color.clear))
        window.isHidden = false
        self.window = window
        go(Self.closed)
    }

    override func tearDown() async throws { window?.isHidden = true }

    private func go(_ shape: PolkaFrameMotion.Shape, still: Bool = false) {
        motion.go(to: shape, still: still, notes: notes) { from in
            pictures.append(from)
            picture = UIView()
            return PolkaFrameMotion.Carried(picture: picture, place: CGRect(x: 0, y: 0, width: 300, height: 300), safeTop: 0, from: from)
        }
    }

    /// Until everything goes to `shape` and the beginning of its way is drawn.
    private func onTheWay(to shape: PolkaFrameMotion.Shape) async {
        for await seen in motion.$seen.values where seen == shape { break }
        try? await Task.sleep(for: PolkaFrameMotion.frame * 2)
    }

    func testAScreenOpensWithEverythingInItsPlace() {
        XCTAssertEqual(motion.seen, Self.closed)
        XCTAssertNil(motion.carried)
        XCTAssertEqual(notes.left, 0)
    }

    func testTheNotesAreLaidOutOnceAndGoWithThePanel() async {
        go(Self.open)
        XCTAssertEqual(motion.laid, Self.open.room, "laid out in the new room at once, under the picture")
        XCTAssertEqual(motion.way, 0)
        XCTAssertEqual(motion.seen, Self.closed, "nothing goes before the page is there")
        await until { self.motion.seen == Self.open }
        XCTAssertEqual(motion.seen, Self.open)
        XCTAssertEqual(motion.way, 1, "the notes and the panel in one motion")
        XCTAssertNotNil(motion.carried?.move)
        await until { self.motion.carried == nil }
        XCTAssertNil(motion.carried)
        XCTAssertEqual(notes.left, 1)
        XCTAssertEqual(pictures, [Self.closed.room])
    }

    func testTurnedBackHalfWayItGoesBackFromWhereItIs() async {
        go(Self.open)
        await onTheWay(to: Self.open)
        go(Self.closed)
        XCTAssertEqual(motion.seen, Self.closed)
        XCTAssertEqual(motion.way, 0)
        XCTAssertEqual(motion.laid, Self.open.room, "nothing is laid out on the way")
        XCTAssertTrue(motion.holdsPanel, "the closed panel is seen until it is out")
        await until { self.motion.carried == nil }
        XCTAssertEqual(motion.laid, Self.closed.room)
        XCTAssertFalse(motion.holdsPanel)
        XCTAssertEqual(pictures.count, 1)
    }

    func testTurnedBackAndForthItEndsWhereItWasAskedLast() async {
        go(Self.open)
        await onTheWay(to: Self.open)
        go(Self.closed)
        go(Self.open)
        XCTAssertEqual(motion.way, 1)
        await until { self.motion.carried == nil }
        XCTAssertEqual(motion.laid, Self.open.room)
        XCTAssertTrue(motion.holdsPanel)
        XCTAssertEqual(notes.left, 1)
    }

    /// Asked back before the page answered: its answer, come late, moves nothing.
    func testALateAnswerOfThePageIsNobodys() async {
        notes.answers = false
        go(Self.open)
        go(Self.closed)
        notes.answers = true
        await until { self.motion.carried == nil }
        XCTAssertEqual(motion.laid, Self.closed.room)
        XCTAssertEqual(motion.seen, Self.closed)
    }

    func testAPageThatDoesNotAnswerIsNotWaitedForLong() async {
        notes.answers = false
        go(Self.open)
        await until { self.motion.seen == Self.open }
        XCTAssertEqual(motion.seen, Self.open)
        XCTAssertNil(motion.carried?.move, "the picture fades where it stands")
        notes.answers = true
    }

    func testAnotherRoomHalfWayGetsAPictureOfTheWay() async {
        go(Self.open)
        await onTheWay(to: Self.open)
        let first = picture
        go(Self.whole)
        XCTAssertEqual(pictures, [Self.closed.room, nil])
        XCTAssertEqual(motion.laid, Self.whole.room)
        await until { self.picture.window != nil }
        XCTAssertNotNil(picture.window, "the new picture is the one seen")
        XCTAssertNil(first.window)
        await until { self.motion.carried == nil }
        XCTAssertEqual(motion.seen, Self.whole)
        XCTAssertFalse(motion.holdsPanel)
    }

    /// Before the page answered, and as the notes are laid out as before at the end of the way back, the picture is what is seen: it stays.
    func testAnotherRoomUnderThePictureKeepsIt() async {
        notes.answers = false
        go(Self.open)
        go(Self.whole)
        XCTAssertEqual(pictures, [Self.closed.room], "no picture of a page no one has seen")
        XCTAssertEqual(motion.laid, Self.whole.room)
        notes.answers = true
        await until { self.motion.carried == nil }
        XCTAssertEqual(motion.seen, Self.whole)
        XCTAssertEqual(motion.laid, Self.whole.room)
    }

    /// The bars alone go: the notes keep their size, so no picture is taken and nothing is laid out.
    func testTheBarsGoWithoutThePanel() async {
        go(Self.away)
        XCTAssertEqual(motion.seen, Self.away)
        go(Self.closed)
        XCTAssertEqual(motion.seen, Self.closed)
        XCTAssertEqual(pictures, [])
        XCTAssertEqual(notes.left, 0)
    }

    /// A panel closed by its cross does not come back with the bars.
    func testAClosedPanelStaysClosedAsTheBarsComeBack() async {
        go(Self.open)
        await until { self.motion.carried == nil }
        go(Self.closed)
        await until { self.motion.carried == nil }
        go(Self.away)
        go(Self.closed)
        XCTAssertFalse(motion.holdsPanel)
        XCTAssertEqual(motion.seen?.panel, false)
    }

    /// The same places at 0 ms (kit rules, «Движение»).
    func testWithReduceMotionItIsThereAtOnce() {
        for shape in [Self.open, Self.away, Self.closed] {
            go(shape, still: true)
            XCTAssertEqual(motion.seen, shape)
            XCTAssertEqual(motion.laid, shape.room)
            XCTAssertNil(motion.carried)
        }
        XCTAssertEqual(notes.left, 0)
    }

    /// E-paper-34: with the panels away the notes stand in the top bar's place, but not where a count's beats show.
    func testTheNotesLeaveTheCountItsPlace() async throws {
        let window = try XCTUnwrap(window)
        var top = CGFloat.zero
        func shown(counts: Bool) -> some View {
            PolkaPieceFrame(away: true, notes: notes) { _ in
                Color.clear.frame(height: PolkaSize.topbar).preference(key: PolkaCountShows.self, value: counts)
            } content: { _, _ in
                Color.clear.onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { top = $0 }
            } panel: { _ in EmptyView() } strip: { EmptyView() } shelf: { EmptyView() } over: { EmptyView() }
        }
        let host = UIHostingController(rootView: shown(counts: false)), high = { window.safeAreaInsets.top }
        window.rootViewController = host
        await until { top == high() }
        XCTAssertEqual(top, high(), accuracy: 1)
        host.rootView = shown(counts: true)
        await until { top == high() + PolkaSize.topbar }
        XCTAssertEqual(top, high() + PolkaSize.topbar, accuracy: 1)
        host.rootView = shown(counts: false)
        try await Task.sleep(for: .milliseconds(500))
        XCTAssertEqual(top, high() + PolkaSize.topbar, accuracy: 1, "they do not move as the music starts")
    }

    /// E-dots-2: the metronome on, the panels go and come back; its dots stand still at the top, and the notes stir at no moment.
    func testTheDotsAndTheNotesStayAsTheBarGoesFromUnderThem() async throws {
        let window = try XCTUnwrap(window)
        var tops: [CGFloat] = [], dots: [CGFloat] = [], bar = CGFloat.zero
        func shown(away: Bool) -> some View {
            PolkaPieceFrame(away: away, notes: notes) { _ in
                Color.clear.frame(height: PolkaSize.topbar).onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { bar = $0 }
                    .overlay {
                        Color.clear.preference(key: PolkaCountShows.self, value: true)
                            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { dots.append($0) }
                            .polkaStaysAsTheBarGoes()
                    }
            } content: { _, _ in
                Color.clear.onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { tops.append($0) }
            } panel: { _ in EmptyView() } strip: { EmptyView() } shelf: { EmptyView() } over: { EmptyView() }
        }
        let host = UIHostingController(rootView: shown(away: false)), high = { window.safeAreaInsets.top }
        window.rootViewController = host
        await until { tops.last == high() + PolkaSize.topbar }
        let there = bar
        XCTAssertEqual(dots.last ?? 0, high(), accuracy: 1)
        (tops, dots) = ([], [])
        for (away, stands) in [(true, 0), (false, there)] {
            host.rootView = shown(away: away)
            await until { abs(bar - stands) <= 1 }
            XCTAssertEqual(bar, stands, accuracy: 1, "the bar itself goes")
        }
        XCTAssertEqual(dots.filter { abs($0 - high()) > 1 }, [], "at no moment of the way")
        XCTAssertEqual(tops.filter { abs($0 - high() - PolkaSize.topbar) > 1 }, [])
    }

    /// E-takes-12: with the panels away the take's plaque stands under the beats, and the notes or a PDF's pages under both; it is never in
    /// their row as the panels come back.
    func testThePlaqueStandsUnderTheBeats() async throws {
        let window = try XCTUnwrap(window), high = { window.safeAreaInsets.top }
        for fills in [false, true] {
            var top = CGFloat.zero, bar = CGFloat.zero, stood: [CGFloat] = []
            func shown(away: Bool) -> some View {
                PolkaPieceFrame(away: away, notes: notes, fills: fills, plaque: PolkaFramePlaque(
                    Color.clear.frame(width: PolkaSize.topbar, height: PolkaSize.recordPlaque)
                        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { stood.append($0) })) { _ in
                    Color.clear.frame(height: PolkaSize.topbar).preference(key: PolkaCountShows.self, value: true)
                        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { bar = $0 }
                } content: { _, _ in
                    Color.clear.onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { top = $0 }
                } panel: { _ in EmptyView() } strip: { EmptyView() } shelf: { EmptyView() } over: { EmptyView() }
            }
            let host = UIHostingController(rootView: shown(away: true))
            window.rootViewController = host
            let stands = { high() + PolkaSize.topbar + PolkaFramePlaque.gap }, under = { high() + PolkaSize.topbar + PolkaFramePlaque.room }
            await until { abs(top - under()) <= 1 && abs((stood.last ?? 0) - stands()) <= 1 }
            XCTAssertEqual(stood.last ?? 0, stands(), accuracy: 1)
            XCTAssertEqual(top, under(), accuracy: 1)
            stood = []
            host.rootView = shown(away: false)
            await until { abs(bar - high() - PolkaSize.topbar) <= 1 }
            XCTAssertEqual(bar, high() + PolkaSize.topbar, accuracy: 1, "the bar is back")
            // The status bar, which a PDF hides, may move it a little.
            XCTAssertEqual(stood.filter { abs($0 - stands()) > PolkaSize.topbar / 2 }, [], "never in the beats' row")
        }
    }

    // MARK: - The way of a page

    func testAPagesWayIsToldByWhereItStoodAndStands() throws {
        let move = try XCTUnwrap(PolkaPageMove(from: CGRect(x: 10, y: 40, width: 200, height: 300), to: CGRect(x: 0, y: 20, width: 100, height: 150)))
        XCTAssertEqual(move.scale, 0.5)
        XCTAssertEqual(move.move, CGPoint(x: -5, y: 0))
        XCTAssertNil(PolkaPageMove(from: .zero, to: CGRect(x: 0, y: 0, width: 1, height: 1)))
        // The view stood at (0, 64) of the room and stands at (0, 0).
        XCTAssertEqual(move.inRoom(from: CGPoint(x: 0, y: 64), to: .zero).move, CGPoint(x: -5, y: -32))
    }

    /// The picture and the live page lie one on the other all the way, from the page's old place to its new one.
    func testThePictureAndThePageAreOnePage() throws {
        let move = PolkaPageMove(scale: 0.7, move: CGPoint(x: 12, y: -40))
        func place(_ point: CGPoint, by way: PolkaPageMove) -> CGPoint { CGPoint(x: point.x * way.scale + way.move.x, y: point.y * way.scale + way.move.y) }
        let old = CGPoint(x: 120, y: 480), new = place(old, by: move)
        for way in [0, 0.25, 0.5, 1] {
            let picture = place(old, by: PolkaOnItsWay.at(way, of: move, live: false)), live = place(new, by: PolkaOnItsWay.at(way, of: move, live: true))
            XCTAssertEqual(picture.x, live.x, accuracy: 0.001)
            XCTAssertEqual(picture.y, live.y, accuracy: 0.001)
        }
        XCTAssertEqual(place(new, by: PolkaOnItsWay.at(0, of: move, live: true)).y, old.y, accuracy: 0.001, "it begins where the page was")
        XCTAssertEqual(PolkaOnItsWay.at(1, of: move, live: true), PolkaPageMove(scale: 1, move: .zero), "and ends where it is")
        XCTAssertEqual(PolkaOnItsWay.at(0.5, of: nil, live: true), PolkaPageMove(scale: 1, move: .zero))
    }

    func testTheScoresPageTellsItsWay() {
        XCTAssertEqual(PolkaCarriedScore.move(["scale": 0.5, "x": 3, "y": -7.5]), PolkaPageMove(scale: 0.5, move: CGPoint(x: 3, y: -7.5)))
        XCTAssertNil(PolkaCarriedScore.move(NSNull()))
        XCTAssertNil(PolkaCarriedScore.move(["scale": 0, "x": 0, "y": 0]))
    }
}

/// Notes that answer how they came as soon as they may.
@MainActor
private final class Notes: PolkaCarriedNotes {
    let view = UIView()
    var answers = true
    private(set) var left = 0

    func leave() { left += 1 }

    func arrive() async -> PolkaPageMove? {
        while !answers { try? await Task.sleep(for: .milliseconds(5)) }
        return PolkaPageMove(scale: 0.7, move: CGPoint(x: 0, y: 12))
    }
}
