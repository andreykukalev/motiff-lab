import UIKit
import XCTest

@testable import MotiffLab

/// How many starts were engraved, counted on the core thread and read once it answered.
private final class Count: @unchecked Sendable {
    var value = 0
}

/// A mark in the page's ink over the left half of a 40×20 excerpt, as Verovio's SVG is styled (excerpt.css).
private let half = PolkaNotesExcerpt(
    svg: #"<svg class="definition-scale" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 40 20"><rect width="20" height="20"/></svg>"#,
    width: 40, height: 20)

/// The starts of places in notes as pictures (PolkaExcerptImages; docs/performance.md; review of #1076, MUST 2): a
/// start is engraved and drawn once however often its row comes, as an image with nothing under the notes; the
/// pictures of the notes as engraved before are forgotten.
@MainActor
final class PolkaExcerptImagesTests: XCTestCase {
    private func key(bars: ClosedRange<Int> = 1...2, notes: Int = 0) -> PolkaExcerptImages.Key {
        PolkaExcerptImages.Key(piece: 7, notes: notes, bars: bars, semitones: 0, dark: false)
    }

    /// The alpha of the pixel at a point of `image`, from 0 to 255.
    private func alpha(of image: UIImage, at point: CGPoint) throws -> UInt8 {
        let cgImage = try XCTUnwrap(image.cgImage)
        let context = try XCTUnwrap(CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let scale = CGFloat(cgImage.width) / image.size.width
        // Core Graphics counts from the bottom: the image is drawn so that `point` from its top left lands on the pixel.
        context.draw(cgImage, in: CGRect(x: -point.x * scale, y: -(CGFloat(cgImage.height) - point.y * scale - 1),
                                         width: CGFloat(cgImage.width), height: CGFloat(cgImage.height)))
        return try XCTUnwrap(context.data).load(fromByteOffset: 3, as: UInt8.self)
    }

    func testAStartIsEngravedAndDrawnOnceAndKeptAsAPictureWithNothingUnderTheNotes() async throws {
        let count = Count()
        let images = PolkaExcerptImages { _ in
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

    func testAPlacesStartIsItsFirstTwoBars() {
        XCTAssertEqual(PolkaExcerptImages.Key.start(of: 5...12), 5...6)
        XCTAssertEqual(PolkaExcerptImages.Key.start(of: 7...7), 7...7)
    }

    func testAStartThatCannotBeEngravedIsAskedOnce() async {
        let count = Count()
        let images = PolkaExcerptImages { _ in
            count.value += 1
            return nil
        }
        let none = await images.image(key())
        let still = await images.image(key())
        XCTAssertNil(none)
        XCTAssertNil(still)
        XCTAssertEqual(count.value, 1)
    }

    func testThePicturesOfTheNotesEngravedBeforeAreForgotten() async {
        let count = Count()
        let images = PolkaExcerptImages { _ in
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
