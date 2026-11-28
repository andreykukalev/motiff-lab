import SwiftUI
import XCTest

@testable import MotiffLab

/// «Вид страницы» (ADR 0036 section 3, spec score-reading §4, v1.7 e-3): the choices kept on this iPad for every piece,
/// «По страницам» first, a page in portrait and two side by side in landscape, which portrait never offers.
@MainActor
final class PageViewTests: XCTestCase {
    private func freshDefaults() -> UserDefaults {
        UserDefaults(suiteName: "page-view-\(UUID().uuidString)")!
    }

    func testPagesTurnByDefaultAPageInPortraitAndTwoInLandscape() {
        let settings = PageViewSettings.saved(in: freshDefaults())
        XCTAssertEqual(settings.turning, .pages)
        XCTAssertEqual(settings.shown(landscape: false), PageViewSettings.Shown(turning: .pages, size: .page))
        XCTAssertEqual(settings.shown(landscape: true), PageViewSettings.Shown(turning: .pages, size: .two))
        XCTAssertEqual(settings.shown(landscape: true).page, ["turning": "pages", "size": "two"], "what the score's page is told")
    }

    func testTwoSideBySideAreOfferedOnlyInLandscape() {
        XCTAssertEqual(PageViewSettings.sizes(landscape: true), [.page, .width, .two])
        XCTAssertEqual(PageViewSettings.sizes(landscape: false), [.page, .width])
        let model = PageViewModel(defaults: freshDefaults())
        model.choose(.two, landscape: false)
        XCTAssertEqual(model.settings.portraitSize, .page, "portrait does not take two side by side")
    }

    func testEachChoiceIsKeptOnTheDeviceForEveryPieceAndEachShapeKeepsItsSize() {
        let defaults = freshDefaults()
        let model = PageViewModel(defaults: defaults)
        model.choose(.scroll)
        model.choose(.width, landscape: false)
        model.choose(.page, landscape: true)
        let kept = PageViewSettings.saved(in: defaults)
        XCTAssertEqual(kept.turning, .scroll)
        XCTAssertEqual(kept.size(landscape: false), .width)
        XCTAssertEqual(kept.size(landscape: true), .page)
        XCTAssertEqual(PageViewModel(defaults: defaults).settings, kept, "the next screen opens with them")
    }

    func testWhatTheDeviceDoesNotKnowIsTheDefault() {
        let defaults = freshDefaults()
        defaults.set("book", forKey: PageViewSettings.turningKey)
        defaults.set("two", forKey: PageViewSettings.sizeKey(landscape: false))
        defaults.set("huge", forKey: PageViewSettings.sizeKey(landscape: true))
        XCTAssertEqual(PageViewSettings.saved(in: defaults), PageViewSettings())
    }

    func testTheKeysAndPedalsTurnForwardAndBack() {
        let forward = PageTurnKeys.keys.filter { $0.1 == 1 }.map { $0.0 }
        let back = PageTurnKeys.keys.filter { $0.1 == -1 }.map { $0.0 }
        XCTAssertEqual(forward, [.rightArrow, .downArrow, .pageDown])
        XCTAssertEqual(back, [.leftArrow, .upArrow, .pageUp])
    }
}
