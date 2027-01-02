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
    private static let away = Shape(room: .init(tall: true), panel: false, bars: false)
    private static let falling = Shape(room: .init(foot: 200), panel: false, foot: true, bars: true)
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
        window.overrideUserInterfaceStyle = .dark // whatever the app's theme is now: what these tests leave behind is seen in PolkaPageTests
        window.rootViewController = UIHostingController(rootView: PolkaCarriedContent(
            motion: motion, room: CGSize(width: 300, height: 300), safeTop: 0, ground: .clear, content: Color.clear))
        window.isHidden = false
        self.window = window
        go(Self.closed)
    }

    /// The views go too: XCTest keeps every test to the end of the run, this window in it, and a hidden window's frame with the panels
    /// away keeps the dark status bar's window on the screen in the dark theme.
    override func tearDown() async throws {
        window?.isHidden = true
        window?.rootViewController = nil
        window = nil
    }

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

    /// «Падающие ноты» in a panel's place: one motion, each held until it is out.
    func testWhatStandsAtTheFootComesAsThePanelGoes() async {
        go(Self.open)
        await until { self.motion.seen == Self.open && self.motion.carried == nil }
        go(Self.falling)
        XCTAssertEqual(motion.laid, Self.falling.room, "the notes laid out in their lower room at once")
        await until { self.motion.seen == Self.falling }
        XCTAssertTrue(motion.holdsPanel && motion.holdsFoot, "both are seen on the way")
        await until { self.motion.carried == nil }
        XCTAssertFalse(motion.holdsPanel)
        go(Self.closed)
        await until { self.motion.carried == nil && self.motion.seen == Self.closed }
        XCTAssertFalse(motion.holdsFoot)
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

    /// The bars alone go: the notes have their room too, laid out in it once under their picture, and back the same way.
    func testTheNotesGetTheBarsRoomAsTheyGo() async {
        for (shape, before) in [(Self.away, Self.closed), (Self.closed, Self.away)] {
            go(shape)
            XCTAssertEqual(motion.laid, shape.room)
            XCTAssertEqual(pictures.last, before.room)
            await until { self.motion.carried == nil }
            XCTAssertEqual(motion.seen, shape)
        }
        XCTAssertEqual(notes.left, 2)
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

    /// E-paper-34: with the panels away the notes stand in the top bar's place, and the take's plaque over them, or over a PDF's pages.
    func testWithTheBarAwayTheNotesHaveItsPlaceAndThePlaqueItsOwn() async throws {
        let window = try XCTUnwrap(window), high = { window.safeAreaInsets.top }
        for plaque in [false, true] {
            var top = CGFloat.zero, stood = CGFloat.zero
            let held = PolkaFramePlaque(Color.clear.frame(width: PolkaSize.topbar, height: PolkaSize.recordPlaque)
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { stood = $0 })
            window.rootViewController = UIHostingController(rootView: PolkaPieceFrame(away: true, notes: notes, plaque: plaque ? held : nil) { _ in
                Color.clear.frame(height: PolkaSize.topbar)
            } content: { _, _ in
                Color.clear.onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { top = $0 }
            } panel: { _ in EmptyView() } strip: { EmptyView() } shelf: { EmptyView() } over: { EmptyView() })
            let under = { high() + (plaque ? PolkaFramePlaque.room : 0) }
            await until { abs(top - under()) <= 1 && (!plaque || abs(stood - high() - PolkaFramePlaque.gap) <= 1) }
            XCTAssertEqual(top, under(), accuracy: 1)
            if plaque { XCTAssertEqual(stood, high() + PolkaFramePlaque.gap, accuracy: 1) }
        }
    }

    /// E-paper-33: with the panels away the notes have all the screen between the system's bars, the shelf's place too; back, what the bars leave.
    /// Another sheet of notes (`grows`; E-paper-35) stays under the top bar's place and has the shelf's; what is no sheet stays as it was.
    func testWithThePanelsAwayTheNotesReachTheFoot() async throws {
        let window = try XCTUnwrap(window)
        var room = CGRect.zero
        func shown(away: Bool, notes: PolkaCarriedNotes?, grows: Bool) -> some View {
            PolkaPieceFrame(hasStrip: true, away: away, notes: notes, grows: grows) { _ in Color.clear.frame(height: PolkaSize.topbar) } content: { _, _ in
                Color.clear.onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { room = $0 }
            } panel: { _ in EmptyView() } strip: { EmptyView() } shelf: { Color.clear.frame(height: PolkaSize.shelf) } over: { EmptyView() }
        }
        let host = UIHostingController(rootView: shown(away: false, notes: notes, grows: false))
        window.rootViewController = host
        for (away, notes, grows) in [(true, notes, false), (false, notes, false), (true, nil, true), (false, nil, true), (true, nil, false)] as [(Bool, Notes?, Bool)] {
            host.rootView = shown(away: away, notes: notes, grows: grows)
            let tall = away && (notes != nil || grows)
            let top = { window.safeAreaInsets.top + (tall && notes != nil ? 0 : PolkaSize.topbar) }
            let foot = { window.bounds.height - window.safeAreaInsets.bottom - (tall ? 0 : PolkaSize.stripRest + PolkaSize.shelf) }
            await until { abs(room.minY - top()) <= 1 && abs(room.maxY - foot()) <= 1 }
            XCTAssertEqual(room.minY, top(), accuracy: 1)
            XCTAssertEqual(room.maxY, foot(), accuracy: 1)
        }
    }

    /// The pencil's panel over the map goes out of sight whole with the panels, however high it is.
    func testWhatStandsOverTheShelfGoesWholeUnderTheFoot() async throws {
        let window = try XCTUnwrap(window)
        var top = CGFloat.zero
        func shown(away: Bool) -> some View {
            PolkaPieceFrame(hasStrip: true, away: away, notes: notes) { _ in Color.clear.frame(height: PolkaSize.topbar) } content: { _, _ in Color.clear } panel: { _ in EmptyView() } strip: {
                Color.clear.frame(height: 3 * PolkaSize.shelf).onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { top = $0 }
            } shelf: { Color.clear.frame(height: PolkaSize.shelf) } over: { EmptyView() }
        }
        let host = UIHostingController(rootView: shown(away: false)), foot = { window.bounds.height - window.safeAreaInsets.bottom }
        window.rootViewController = host
        await until { abs(top - foot() + 4 * PolkaSize.shelf) <= 1 }
        XCTAssertEqual(top, foot() - 4 * PolkaSize.shelf, accuracy: 1)
        host.rootView = shown(away: true)
        await until { top >= window.bounds.height - 1 }
        XCTAssertGreaterThanOrEqual(top, window.bounds.height - 1)
    }

    /// The foot's edge under the finger (behavior.ru.md, 4.4.9): the notes are laid out once, over the lowest it can be, and it is as high as the finger
    /// says at every step; let go, it goes on from there, not from where the notes were laid out.
    func testTheFootFollowsTheFingerAndTheNotesAreLaidOutOnce() async throws {
        let window = try XCTUnwrap(window)
        var height = CGFloat.zero, heights: [CGFloat] = [], rooms: [CGFloat] = []
        func shown(_ foot: CGFloat, held: CGFloat? = nil) -> some View {
            PolkaPieceFrame(notes: notes, foot: PolkaFrameFoot(height: { _ in foot }, held: held.map { .init(height: $0, lowest: 100) }) {
                Color.clear.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0; heights.append($0) }
            }) { _ in Color.clear.frame(height: PolkaSize.topbar) } content: { _, _ in
                Color.clear.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { rooms.append($0) }
            } panel: { _ in EmptyView() } strip: { EmptyView() } shelf: { Color.clear.frame(height: PolkaSize.shelf) } over: { EmptyView() }
        }
        let host = UIHostingController(rootView: shown(200))
        window.rootViewController = host
        await until { height == 200 && !rooms.isEmpty }
        let stood = try XCTUnwrap(rooms.last)
        host.rootView = shown(200, held: 200)
        await until { rooms.last == stood + 100 }
        XCTAssertEqual(try XCTUnwrap(rooms.last), stood + 100, accuracy: 1, "over the lowest it can be")
        let taken = rooms.count, left = notes.left
        for finger in [220, 260, 300] as [CGFloat] {
            host.rootView = shown(200, held: finger)
            await until { height == finger }
            XCTAssertEqual(height, finger, accuracy: 1)
        }
        XCTAssertEqual(rooms.count, taken, "only carried meanwhile")
        heights = []
        host.rootView = shown(300)
        await until { rooms.count > taken }
        try? await Task.sleep(for: PolkaFrameMotion.frame * 4)
        XCTAssertEqual(heights.min() ?? height, 300, accuracy: 1, "it stays where the finger left it")
        XCTAssertEqual(notes.left, left + 1, "the page is waited for")
        XCTAssertEqual(try XCTUnwrap(rooms.last), stood - 100, accuracy: 1)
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
