import SwiftUI
import XCTest

@testable import MotiffLab

/// The page of notes is white in both themes, and what lies on it is drawn in the light one's values (kit rules, «Белая
/// страница и тёплая бумага», 24.12; #1284); what is round it follows the theme.
@MainActor
final class PolkaPageTests: XCTestCase {
    /// What a view's ground is on the screen: the page's white, a theme's paper, or another colour.
    private enum Ground: Equatable {
        case white, day, night, other
    }

    func testThePageAndThePenAreTheSameInBothThemes() {
        XCTAssertEqual(PolkaPalette.page.value(in: .dark), PolkaRGBA(0xFFFFFF))
        XCTAssertEqual(PolkaPalette.page.value(in: .light), PolkaRGBA(0xFFFFFF))
        XCTAssertEqual(PolkaPen.graphite, PolkaPalette.pencil.light, "graphite is the pencil on the white page")
        XCTAssertEqual(PolkaMarker.yellow, PolkaRGBA(0xF2CB2E))
    }

    /// In the dark theme what lies on the page is drawn light, and what does not lie on it now keeps the screen's theme.
    func testWhatLiesOnThePageIsDrawnInTheLightTheme() throws {
        let paper = PolkaColor.paper
        XCTAssertEqual(try ground(of: paper.polkaOnPage()), Ground.day)
        XCTAssertEqual(try ground(of: paper.polkaOnPage(false)), Ground.night)
    }

    /// A panel's notes stand on a white card in both themes (kit rules, «Что такое страница»).
    func testNotesInAPanelStandOnAWhiteCard() throws {
        let notes = Color.clear.frame(width: 60, height: 60).polkaNotesCard()
        XCTAssertEqual(try ground(of: notes.background(PolkaColor.paper)), Ground.white)
        XCTAssertEqual(try ground(of: Color.clear.frame(width: 60, height: 60).polkaNotesCard(false).background(PolkaColor.paper)), Ground.night)
        XCTAssertEqual(try ground(of: notes.background(Color.red), in: .light), Ground.white)
    }

    /// With the panels away, and in sight-reading, the whole screen is the page (canvas BP-10); with them it is the theme's
    /// paper. A PDF's own screen stays dark round its pages (PS-17).
    func testTheScreenIsWhiteOnceThePanelsAreAway() throws {
        XCTAssertEqual(try ground(of: frame(away: false)), Ground.night)
        XCTAssertEqual(try ground(of: frame(away: true)), Ground.white)
        XCTAssertEqual(try ground(of: frame(away: false, bare: true)), Ground.white)
        XCTAssertEqual(try ground(of: frame(away: true, fills: true)), Ground.night)
    }

    /// E-sight-5, E-sight-7: read at sight, the notes begin under the exit slider and end above the words of the page in view,
    /// higher for a larger text; else they have the whole room.
    func testTheNotesStandBetweenTheSliderAndTheNumberOfThePageAtSight() throws {
        let session = PolkaPieceSession(piece: OpenPiece(id: 9_000_781, title: "None", pages: [], timemap: ""))
        session.score.handle(.pages(first: 1, last: 1, count: 4))
        var top: CGFloat = 0
        func height(atSight on: Bool, _ size: DynamicTypeSize = .large) throws -> CGFloat {
            var notes: CGFloat = 0
            _ = try ground(of: PolkaColor.page
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { notes = $0 }
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named("room")).minY } action: { top = $0 }
                .modifier(PolkaSightPages(session: session, on: on))
                .coordinateSpace(.named("room"))
                .dynamicTypeSize(size))
            return notes
        }
        let room = try height(atSight: false)
        XCTAssertEqual(top, 0)
        let words = try room - height(atSight: true) - PolkaExitSlider.room
        XCTAssertEqual(top, PolkaExitSlider.room)
        XCTAssertGreaterThan(words, PolkaSpace.sm + 10, "a line of words and the space under it")
        XCTAssertGreaterThan(try room - height(atSight: true, .accessibility3) - PolkaExitSlider.room, words)
    }

    /// Under the lanes, which follow the theme, the shelf's empty place does too; over their notes it is the page.
    func testTheFootUnderTheLanesFollowsTheTheme() throws {
        let lanes = frame(away: true, content: Color.clear.preference(key: PolkaThemedEnds.self, value: .bottom))
        XCTAssertEqual(try ground(of: lanes, up: 20), Ground.night)
        XCTAssertEqual(try ground(of: lanes, up: 280), Ground.white)
    }

    /// The time and the battery are dark on the white page in the dark theme, by a clear window that takes no touch; that
    /// window is gone once the panels are back or the screen goes, and there is none in the light theme.
    func testTheTimeAndTheBatteryAreDarkOnTheWhitePage() async throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        func over() -> PolkaStatusBarWindow? { scene.windows.lazy.compactMap { $0 as? PolkaStatusBarWindow }.first { !$0.isHidden } }
        XCTAssertNil(over(), "left on the screen by an earlier test")
        let window = UIWindow(windowScene: scene)
        window.overrideUserInterfaceStyle = .dark
        let host = UIHostingController(rootView: frame(away: true))
        window.rootViewController = host
        window.isHidden = false
        defer { window.isHidden = true }
        await until { over() != nil && scene.statusBarManager?.statusBarStyle == .darkContent }
        XCTAssertEqual(scene.statusBarManager?.statusBarStyle, .darkContent)
        XCTAssertNil(try XCTUnwrap(over()).hitTest(CGPoint(x: 100, y: 100), with: nil), "a touch goes to the app under it")

        host.rootView = frame(away: false)
        await until { over() == nil }
        XCTAssertNil(over(), "the panels are back")
        host.rootView = frame(away: true)
        await until { over() != nil }
        XCTAssertNotNil(over())
        window.rootViewController = nil
        await until { over() == nil }
        XCTAssertNil(over(), "the screen is gone")

        window.overrideUserInterfaceStyle = .light
        window.rootViewController = UIHostingController(rootView: frame(away: true))
        await until(0.5) { over() != nil }
        XCTAssertNil(over(), "the light theme's bar is dark already")
    }

    /// A PDF's pages have the whole screen while the panels are away, and in sight-reading what its slider and its numbers,
    /// however high the text makes them, leave of it (E-sight-6).
    func testSightReadingsSliderAndNumbersLieOnNoPageOfAPdf() async throws {
        let window = UIWindow(windowScene: try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first))
        var pages = CGRect.zero
        func shown(_ clear: EdgeInsets) -> some View {
            PolkaPieceFrame(away: true, fills: true, clear: clear) { _ in
                Color.clear.frame(height: PolkaSize.topbar)
            } content: { _, _ in
                Color.clear.onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { pages = $0 }
            } panel: { _ in EmptyView() } strip: { EmptyView() } shelf: { Color.clear.frame(height: PolkaSize.shelf) } over: { EmptyView() }
        }
        let host = UIHostingController(rootView: shown(EdgeInsets()))
        window.rootViewController = host
        window.isHidden = false
        defer { window.isHidden = true }
        await until { pages == window.bounds }
        XCTAssertEqual(pages, window.bounds, "the whole screen")

        for number in [PolkaPdfMeasure.sightNumber, 60] {
            host.rootView = shown(PolkaPdfSightReading.clear(number: number))
            let foot = window.bounds.maxY - PolkaSpace.sm - number
            // The time and the battery are away meanwhile, and the safe area at the top with them.
            var slider: CGFloat { window.safeAreaInsets.top + PolkaSize.exitSliderTop + PolkaSize.exitSlider.height }
            await until { abs(pages.maxY - foot) < 1 && abs(pages.minY - slider) < 1 }
            XCTAssertEqual(pages.minY, slider, accuracy: 1, "from the slider's foot")
            XCTAssertEqual(pages.maxY, foot, accuracy: 1, "to the numbers")
            XCTAssertEqual(pages.width, window.bounds.width, accuracy: 1)
        }
    }

    /// NE-02 and NE-24: beside a panel the content gives up its width; under a panel's window, in half of the screen, it keeps
    /// all of it, and only there the panel is taken away from it to come back.
    func testAPanelTakesWidthOfTheContentBesideItAndNoneUnderItsWindow() async throws {
        let window = UIWindow(windowScene: try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first))
        var content = CGFloat.zero, leaves: Bool?
        func shown(_ width: CGFloat, behind: Bool = false) -> some View {
            PolkaPieceFrame(panelOpen: true, panelBehind: behind, leave: {}) { _ in EmptyView() } content: { _, _ in
                Color.clear.onGeometryChange(for: CGFloat.self) { $0.size.width } action: { content = $0 }
            } panel: { _ in LeaveReader { leaves = $0 } } strip: { EmptyView() } shelf: { EmptyView() } over: { EmptyView() }
                .frame(width: width)
        }
        let wide = window.bounds.width, half: CGFloat = 590
        let host = UIHostingController(rootView: shown(wide))
        window.rootViewController = host
        window.isHidden = false
        defer { window.isHidden = true }
        let side = try XCTUnwrap(PolkaPiecePanelLayout(room: window.bounds.size, landscape: false, density: ScreenDensity.now).side)
        await until { content == wide - side }
        XCTAssertEqual(content, wide - side, accuracy: 1)
        XCTAssertEqual(leaves, false, "nothing to take away where the notes are in view")
        host.rootView = shown(half)
        await until { content == half && leaves == true }
        XCTAssertEqual(content, half, accuracy: 1)
        XCTAssertEqual(leaves, true)
        host.rootView = shown(wide, behind: true)
        await until { content == wide }
        XCTAssertEqual(content, wide, accuracy: 1, "a panel behind the notes takes none of their width")
    }

    /// The piece screens' frame with nothing in it: its ground is seen in the middle.
    private func frame<Content: View>(away: Bool, bare: Bool = false, fills: Bool = false, content: Content = Color.clear) -> some View {
        PolkaPieceFrame(bare: bare, away: away, fills: fills) { _ in EmptyView() } content: { _, _ in content } panel: { _ in EmptyView() }
            strip: { EmptyView() } shelf: { EmptyView() } over: { EmptyView() }
    }

    /// The ground in the middle of a view, or `up` from its foot, as it is drawn on the screen in `style`, the dark theme unless said.
    private func ground(of view: some View, in style: UIUserInterfaceStyle = .dark, up: CGFloat = 150) throws -> Ground {
        // Only a window of the app's scene is drawn: the picture of any other is empty.
        let window = UIWindow(windowScene: try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first))
        window.frame = CGRect(x: 0, y: 0, width: 200, height: 300)
        window.overrideUserInterfaceStyle = style
        window.rootViewController = UIHostingController(rootView: view.frame(maxWidth: .infinity, maxHeight: .infinity))
        window.isHidden = false
        window.layoutIfNeeded()
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1)) // SwiftUI's first drawing
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.preferredRange = .standard
        let picture = UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        window.isHidden = true
        window.rootViewController = nil // a hidden window may live on, and the dark bar's window over the screen with it
        let image = try XCTUnwrap(picture.cgImage)
        var pixel: [UInt8] = [0, 0, 0, 0]
        let context = try XCTUnwrap(CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: -100, y: -up, width: CGFloat(image.width), height: CGFloat(image.height)))
        XCTAssertEqual(pixel[3], 255, "the view is not drawn")
        if pixel[0] > 250, pixel[1] > 250, pixel[2] > 250 { return .white }
        if zip(pixel, [0xF8, 0xF1, 0xEA]).allSatisfy({ abs(Int($0) - $1) <= 3 }) { return .day }
        return pixel[0] < 40 && pixel[1] < 40 && pixel[2] < 40 ? .night : .other
    }
}

/// Tells whether a panel is given what takes it away (`polkaPanelLeave`).
private struct LeaveReader: View {
    let told: (Bool) -> Void
    @Environment(\.polkaPanelLeave) private var leave

    var body: some View {
        Color.clear.onChange(of: leave != nil, initial: true) { _, leaves in told(leaves) }
    }
}
