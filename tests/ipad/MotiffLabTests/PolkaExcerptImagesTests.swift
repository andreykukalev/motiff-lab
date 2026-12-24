import UIKit
import WebKit
import XCTest

@testable import MotiffLab

/// How many starts were engraved, counted on the core thread and read once it answered.
private final class Count: @unchecked Sendable {
    var value = 0
}

/// A mark over the left half of a 40×20 excerpt, in the colour Verovio gives its notes, which the page turns into its ink.
private let half = PolkaNotesExcerpt(
    svg: #"<svg class="definition-scale" color="black" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 40 20"><rect width="20" height="20"/></svg>"#,
    width: 40, height: 20)

/// A page that answers nothing, for the starts that are never drawn.
@MainActor
private final class NoPage: ScorePage {
    func run(_ command: PageCommand, _ argument: Any?) async throws -> Any? { nil }
    func post(_ command: PageCommand, _ argument: Any) {}
}

/// The starts of places in notes as pictures (PolkaExcerptImages; docs/performance.md; review of #1076, MUST 2): a
/// start is engraved and drawn once however often its row comes, as an image with nothing under the notes; the
/// pictures of the notes as engraved before are forgotten. The pictures are drawn by the score's own page in WebKit
/// (`excerptPicture`), on screen as it is in the app.
@MainActor
final class PolkaExcerptImagesTests: XCTestCase {
    private var window: UIWindow?

    override func tearDown() async throws {
        window = nil
    }

    /// The score's page in the app's own web view on screen, once it offers `excerptPicture`.
    private func scorePage() async throws -> ScorePage {
        let view = ScorePageSpare.make()
        view.frame = CGRect(x: 0, y: 0, width: 1024, height: 1366)
        let holder = UIWindow(frame: view.frame)
        holder.addSubview(view)
        holder.isHidden = false
        window = holder
        view.load(URLRequest(url: BundleSchemeHandler.url("Web/score.html")))
        // The first web view of a run can take a while on a CI runner, as WebKit starts its processes.
        for _ in 0..<300 {
            if (try? await view.evaluateJavaScript("typeof window.motiff?.excerptPicture")) as? String == "function" {
                return WebScorePage(view)
            }
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        throw URLError(.resourceUnavailable)
    }

    private func key(bars: ClosedRange<Int> = 1...2, notes: Int = 0) -> PolkaExcerptImages.Key {
        PolkaExcerptImages.Key(piece: 7, notes: notes, bars: bars, semitones: 0)
    }

    /// The alpha of the pixel at a point of `image`, from 0 to 255; with `byte` 0, its red (under its alpha).
    private func alpha(of image: UIImage, at point: CGPoint, byte: Int = 3) throws -> UInt8 {
        let cgImage = try XCTUnwrap(image.cgImage)
        let context = try XCTUnwrap(CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let scale = CGFloat(cgImage.width) / image.size.width
        // Core Graphics counts from the bottom: the image is drawn so that `point` from its top left lands on the pixel.
        context.draw(cgImage, in: CGRect(x: -point.x * scale, y: -(CGFloat(cgImage.height) - point.y * scale - 1),
                                         width: CGFloat(cgImage.width), height: CGFloat(cgImage.height)))
        return try XCTUnwrap(context.data).load(fromByteOffset: byte, as: UInt8.self)
    }

    func testAStartIsEngravedAndDrawnOnceAndKeptAsAPictureWithNothingUnderTheNotes() async throws {
        let page = try await scorePage()
        // Asked of the page itself first: a page that cannot draw says why here.
        do {
            let answer = try await page.call(.excerptPicture, ["svg": half.svg, "width": half.width, "height": half.height, "scale": 2.0] as [String: Any])
            XCTAssertNotNil(pagePicture(answer, scale: 2), "the page answers a PNG, not \(String(describing: answer).prefix(80))")
        } catch {
            XCTFail("the page could not draw the excerpt: \((error as NSError).userInfo)")
        }
        let count = Count()
        let images = PolkaExcerptImages(page: page) { _ in
            count.value += 1
            return half
        }
        let key = key()
        XCTAssertNil(images.kept(key), "nothing until it is asked")
        async let first = images.image(key)
        async let again = images.image(key)
        let (one, other) = await (first, again)
        let image = try XCTUnwrap(one, "WebKit drew the excerpt")
        XCTAssertTrue(image === other, "two rows asking at once get the one picture")
        let later = await images.image(key)
        XCTAssertTrue(image === later)
        XCTAssertTrue(image === images.kept(key))
        XCTAssertEqual(count.value, 1, "engraved once")
        XCTAssertEqual(image.size.width, 40, accuracy: 1)
        XCTAssertEqual(image.size.height, 20, accuracy: 1)
        XCTAssertGreaterThan(try alpha(of: image, at: CGPoint(x: 8, y: 10)), 200, "the notes' ink")
        XCTAssertEqual(try alpha(of: image, at: CGPoint(x: 32, y: 10)), 0, "nothing under the notes: the row shows through")
    }

    /// Where no score is on the screen (the library's list of a label's places) the pictures' own page draws, standing
    /// in the screen, in the white page's ink whatever the theme (#1284); a start asked before it has loaded waits for it.
    func testThePicturesPageDrawsAStartInThePagesInk() async throws {
        let pictures = PolkaPicturesPage { PolkaExcerptImages(page: $0) { _ in half } }
        let holder = UIWindow(frame: CGRect(x: 0, y: 0, width: 200, height: 200))
        holder.overrideUserInterfaceStyle = .dark
        pictures.view.frame = holder.bounds
        holder.addSubview(pictures.view)
        holder.isHidden = false
        window = holder
        let key = key()
        // Asked before the page is loaded: the call waits for the page to say it is ready.
        Task { _ = await pictures.images.image(key) }
        pictures.load()
        // The first web view of a run can take a while on a CI runner, as WebKit starts its processes.
        var offered = "no page"
        for _ in 0..<300 where pictures.images.kept(key) == nil {
            offered = (try? await pictures.view.evaluateJavaScript("typeof window.motiff?.excerptPicture")) as? String ?? "no page"
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        let image = try XCTUnwrap(pictures.images.kept(key), "the pictures' page drew the excerpt (its excerptPicture: \(offered), ready: \(pictures.loaded))")
        XCTAssertEqual(image.size.width, 40, accuracy: 1)
        XCTAssertGreaterThan(try alpha(of: image, at: CGPoint(x: 8, y: 10)), 200, "the notes' ink")
        XCTAssertLessThan(try alpha(of: image, at: CGPoint(x: 8, y: 10), byte: 0), 60, "the page's ink is dark in the dark theme too")
        XCTAssertEqual(try alpha(of: image, at: CGPoint(x: 32, y: 10)), 0, "nothing under the notes")
    }

    func testAPlacesStartIsItsFirstTwoBars() {
        XCTAssertEqual(PolkaExcerptImages.Key.start(of: 5...12), 5...6)
        XCTAssertEqual(PolkaExcerptImages.Key.start(of: 7...7), 7...7)
    }

    func testAStartThatCannotBeEngravedIsAskedOnce() async {
        let count = Count()
        let images = PolkaExcerptImages(page: NoPage()) { _ in
            count.value += 1
            return nil
        }
        let none = await images.image(key())
        let still = await images.image(key())
        XCTAssertNil(none)
        XCTAssertNil(still)
        XCTAssertEqual(count.value, 1)
    }

    /// The page is not there yet, or its process ended: the start is not kept as one with no picture, so the next
    /// row that comes asks again.
    func testAStartThePageDidNotDrawIsAskedAgain() async {
        let count = Count()
        let images = PolkaExcerptImages(page: NoPage()) { _ in
            count.value += 1
            return half
        }
        let none = await images.image(key())
        let still = await images.image(key())
        XCTAssertNil(none)
        XCTAssertNil(still)
        XCTAssertEqual(count.value, 2)
    }

    func testThePicturesOfTheNotesEngravedBeforeAreForgotten() async throws {
        let page = try await scorePage()
        let count = Count()
        let images = PolkaExcerptImages(page: page) { _ in
            count.value += 1
            return half
        }
        _ = await images.image(key(bars: 1...2))
        _ = await images.image(key(bars: 5...6))
        XCTAssertEqual(count.value, 2, "each start its own picture")
        _ = await images.image(key(bars: 1...2, notes: 1))
        XCTAssertNil(images.kept(key(bars: 5...6)), "the notes were engraved again: the old pictures go")
        XCTAssertNotNil(images.kept(key(bars: 1...2, notes: 1)))
        XCTAssertEqual(count.value, 3)
    }
}
