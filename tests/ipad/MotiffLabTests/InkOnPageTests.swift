import UIKit
import WebKit
import XCTest

@testable import MotiffLab

/// #1381: the stroke the page keeps is to be seen where the stylus wrote it and as it was written, in WebKit itself: the
/// line being written and the page's own, each drawn on the same paper, have the same ink (E-stylus-24). Both go with the
/// run as pictures. The kit's colours and the hidden drawings are tests/pages/ink.mjs'.
@MainActor
final class InkOnPageTests: XCTestCase {
    /// The points of a picture that are the red pen's: how many, down which middle in each column, and how much ink.
    private struct Ink {
        var count = 0
        var middles: [Int: Double] = [:]
        /// How much of the paper's white it took, in red, green and blue, its edges and the grain's speckles too.
        var laid = [0.0, 0.0, 0.0]
    }

    func testTheStrokeKeptIsTheOneThatWasWritten() async throws {
        let kit = try await OpenedKitSession.open(sound: false)
        defer { kit.close() }
        let shown = try await ScorePageOnScreen.offering(.strokeShown)
        defer { shown.window.isHidden = true }
        // Only a window of a scene is on the screen, and only what is there has a picture.
        shown.window.windowScene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        shown.window.windowLevel = .alert
        let web = try XCTUnwrap(shown.window.subviews.compactMap { $0 as? WKWebView }.first)
        let timemap = try JSONSerialization.jsonObject(with: Data(kit.session.piece.timemap.utf8))
        try await shown.page.call(.show, ["pages": kit.session.piece.pages, "timemap": timemap])
        let bars = try await shown.page.call(.frames) as? [[String: Any]]
        let bar = try XCTUnwrap(bars?.first)
        let space = try XCTUnwrap(bar["space"] as? NSNumber).doubleValue, top = try XCTUnwrap(bar["top"] as? NSNumber).doubleValue

        // A wave over the clean paper above the first line, in the web view's points.
        let scroll = web.scrollView, zoom = scroll.zoomScale
        let staff = web.convert(CGPoint(x: 0, y: top * zoom), from: scroll).y, from = max(staff - 60, 30)
        let samples = (0...80).map { InkSample(CGPoint(x: 200 + Double($0) * 4, y: Double(from) + 12 * sin(Double($0) / 8)), pressure: 0.5) }
        let style = LiveInkView.Style(colour: InkPaint.pen("carmine").uiColor, radius: PenSizes.pen[2] * space * Double(zoom) / 2, followsPressure: true,
                                      grain: (origin: scroll.convert(CGPoint.zero, to: web), tile: InkPaint.tile * zoom))
        let live = LiveInkView(frame: web.bounds)
        live.show(samples, style: style)
        live.finish()
        let room = CGRect(x: 180, y: from - 20, width: 360, height: 40)
        let written = picture(of: room) { live.draw(live.bounds) }

        let points = samples.map { sample -> [String: Double] in
            let at = scroll.convert(sample.point, from: web)
            return ["x": at.x / zoom, "y": at.y / zoom, "pressure": sample.pressure]
        }
        let stroke: [String: Any] = ["points": points, "tool": "pen", "colour": "carmine", "width": 2]
        let answer = try await shown.page.call(.anchor, stroke)
        let mark = try XCTUnwrap(answer as? [String: Any])
        try await shown.page.call(.draw, ["marks": [mark]])
        let says = try await shown.page.call(.strokeShown, ["id": mark["id"] as? String ?? ""]) as? Bool
        XCTAssertEqual(says, true)
        try await pictured(web, in: CGRect(x: 180, y: staff, width: 360, height: 60))
        let kept = try await seen(web, in: room)
        for (name, image) in [("written", written), ("kept", kept)] {
            let attachment = XCTAttachment(image: image)
            attachment.name = "stroke-\(name)"
            attachment.lifetime = .keepAlways
            add(attachment)
            // Throwaway, for the full run of 1.29: the two pictures among the walk's.
            if let folder = ProcessInfo.processInfo.environment["SCREENS_DIR"], !folder.isEmpty {
                try image.pngData()?.write(to: URL(fileURLWithPath: folder).appendingPathComponent("ink-stroke-\(name).png"))
                print("SCREEN ink-stroke-\(name)")
            }
        }

        let (one, other) = (try ink(of: written), try ink(of: kept))
        XCTAssertGreaterThan(one.count, 300, "the line being written")
        XCTAssertEqual(Double(other.count) / Double(max(one.count, 1)), 1, accuracy: 0.25, "as thick")
        XCTAssertGreaterThan(other.middles.count, one.middles.count * 9 / 10, "as long")
        let apart = one.middles.compactMap { column, middle in other.middles[column].map { abs($0 - middle) } }.max()
        XCTAssertLessThan(try XCTUnwrap(apart), 3, "in the same place, in pixels at two to a point")
        // As much ink in all: the page's grain may be drawn a little softer than the live line's, never lighter as a whole.
        for (was, now) in zip(one.laid, other.laid) { XCTAssertEqual(now / was, 1, accuracy: 0.12, "in the same colour") }
    }

    /// What the web view shows in `room`.
    private func seen(_ web: WKWebView, in room: CGRect) async throws -> UIImage {
        let snapshot = WKSnapshotConfiguration()
        snapshot.rect = room
        let answered: UIImage? = await withCheckedContinuation { done in
            web.takeSnapshot(with: snapshot) { image, _ in done.resume(returning: image) }
        }
        let taken = try XCTUnwrap(answered)
        return picture(of: CGRect(origin: .zero, size: room.size)) { taken.draw(in: CGRect(origin: .zero, size: room.size)) }
    }

    /// Waits until the page is in the picture, its first line's notes in `room` the sign of it; says so where it never is.
    private func pictured(_ web: WKWebView, in room: CGRect) async throws {
        for _ in 0..<20 {
            let notes = try await seen(web, in: room)
            if try dark(notes) > 300 { return }
            try await Task.sleep(for: .milliseconds(250))
        }
        XCTFail("the simulator gives no picture of the page: scene \(String(describing: web.window?.windowScene))")
    }

    /// `room` of what `draw` draws, on white paper, at two pixels to a point.
    private func picture(of room: CGRect, _ draw: () -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(bounds: room, format: format).image { context in
            UIColor.white.setFill()
            context.fill(room)
            draw()
        }
    }

    /// Every pixel of a picture: its place, red, green and blue.
    private func pixels(of image: UIImage, _ each: (_ x: Int, _ y: Int, _ colour: [Double]) -> Void) throws {
        let picture = try XCTUnwrap(image.cgImage), space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try XCTUnwrap(CGContext(data: nil, width: picture.width, height: picture.height, bitsPerComponent: 8, bytesPerRow: picture.width * 4,
                                              space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(picture, in: CGRect(x: 0, y: 0, width: picture.width, height: picture.height))
        let bytes = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
        for y in 0..<picture.height {
            for x in 0..<picture.width {
                let at = (y * picture.width + x) * 4
                each(x, y, [Double(bytes[at]), Double(bytes[at + 1]), Double(bytes[at + 2])])
            }
        }
    }

    /// How much of a picture is as dark as the notes.
    private func dark(_ image: UIImage) throws -> Int {
        var count = 0
        try pixels(of: image) { _, _, colour in count += colour[0] < 100 ? 1 : 0 }
        return count
    }

    private func ink(of image: UIImage) throws -> Ink {
        var ink = Ink(), rows: [Int: [Int]] = [:]
        // The pen's green is 50 of the paper's 255: more than half of it is there, and nothing black.
        try pixels(of: image) { x, y, colour in
            // Red, not the grey of the notes' edges.
            if colour[0] - colour[1] > 10 {
                for part in 0..<3 { ink.laid[part] += 255 - colour[part] }
            }
            guard colour[0] > 150, colour[1] < 140 else { return }
            ink.count += 1
            rows[x, default: []].append(y)
        }
        ink.middles = rows.mapValues { Double($0.reduce(0, +)) / Double($0.count) }
        return ink
    }
}
