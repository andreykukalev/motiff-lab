import UIKit
import WebKit
import XCTest

@testable import MotiffLab

/// #1381: the stroke the page keeps is to be seen where the stylus wrote it and as it was written, in WebKit itself: the
/// line being written and the page's own, each drawn on the same paper, have the same ink (E-stylus-24). Both go with the
/// run as pictures. The kit's colours and the hidden drawings are tests/pages/ink.mjs'.
@MainActor
final class InkOnPageTests: XCTestCase {
    /// The points of a picture that are the red pen's: how many, down which middle in each column, and their colour.
    private struct Ink {
        var count = 0
        var middles: [Int: Double] = [:]
        var colour = [0.0, 0.0, 0.0]
    }

    func testTheStrokeKeptIsTheOneThatWasWritten() async throws {
        let kit = try await OpenedKitSession.open(sound: false)
        defer { kit.close() }
        let shown = try await ScorePageOnScreen.offering(.strokeShown)
        defer { shown.window.isHidden = true }
        let web = try XCTUnwrap(shown.window.subviews.compactMap { $0 as? WKWebView }.first)
        let timemap = try JSONSerialization.jsonObject(with: Data(kit.session.piece.timemap.utf8))
        try await shown.page.call(.show, ["pages": kit.session.piece.pages, "timemap": timemap])
        let bars = try await shown.page.call(.frames) as? [[String: Any]]
        let bar = try XCTUnwrap(bars?.first)
        let space = try XCTUnwrap(bar["space"] as? NSNumber).doubleValue, top = try XCTUnwrap(bar["top"] as? NSNumber).doubleValue

        // A wave over the clean paper above the first line, in the web view's points.
        let scroll = web.scrollView, zoom = scroll.zoomScale
        let from = max(web.convert(CGPoint(x: 0, y: top * zoom), from: scroll).y - 60, 30)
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
        let kept = try await seen(web, in: room)
        for (name, image) in [("written", written), ("kept", kept)] {
            let attachment = XCTAttachment(image: image)
            attachment.name = "stroke-\(name)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }

        let (one, other) = (try ink(of: written), try ink(of: kept))
        XCTAssertGreaterThan(one.count, 300, "the line being written")
        if other.count == 0 { print("INK", try await whatThePageHas(web, in: room)) }
        XCTAssertEqual(Double(other.count) / Double(max(one.count, 1)), 1, accuracy: 0.25, "as thick")
        XCTAssertGreaterThan(other.middles.count, one.middles.count * 9 / 10, "as long")
        let apart = one.middles.compactMap { column, middle in other.middles[column].map { abs($0 - middle) } }.max()
        XCTAssertLessThan(try XCTUnwrap(apart), 3, "in the same place, in pixels at two to a point")
        for (was, now) in zip(one.colour, other.colour) { XCTAssertEqual(was, now, accuracy: 12, "in the same colour") }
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

    private func whatThePageHas(_ web: WKWebView, in room: CGRect) async throws -> String {
        var said: [String] = []
        func look(_ name: String, _ script: String) async throws {
            let answer = try? await web.evaluateJavaScript(script)
            try await Task.sleep(for: .milliseconds(300))
            said.append("\(name): \(try ink(of: try await seen(web, in: room)).count) red; \(answer ?? "-")")
        }
        try await look("later", """
            (() => { const path = document.querySelector("#ink path"), box = path.getBoundingClientRect(), look = getComputedStyle(path);
              return JSON.stringify([box.x, box.y, box.width, box.height, look.fill, look.opacity, scrollX, scrollY, innerWidth, path.getAttribute("d").slice(0, 80), getComputedStyle(document.querySelector("#grain rect.carmine")).fill]); })()
            """)
        try await look("no mask", ##"document.querySelectorAll("#grain rect").forEach((rect) => rect.removeAttribute("mask")); "" "##)
        try await look("plain", ##"document.querySelector("#ink path").style.fill = "rgb(199, 50, 60)"; "" "##)
        try await look("on top", ##"document.getElementById("ink").style.zIndex = 9; "" "##)
        let all = try await seen(web, in: web.bounds)
        said.append("picture: " + (all.preparingThumbnail(of: CGSize(width: 512, height: 683))?.jpegData(compressionQuality: 0.5)?.base64EncodedString() ?? "-"))
        return said.joined(separator: "\n")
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

    private func ink(of image: UIImage) throws -> Ink {
        let picture = try XCTUnwrap(image.cgImage), space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try XCTUnwrap(CGContext(data: nil, width: picture.width, height: picture.height, bitsPerComponent: 8, bytesPerRow: picture.width * 4,
                                              space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(picture, in: CGRect(x: 0, y: 0, width: picture.width, height: picture.height))
        let pixels = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
        var ink = Ink(), rows: [Int: [Int]] = [:]
        for y in 0..<picture.height {
            for x in 0..<picture.width {
                let at = (y * picture.width + x) * 4
                // The pen's green is 50 of the paper's 255: more than half of it is there, and nothing black.
                guard pixels[at] > 150, pixels[at + 1] < 140 else { continue }
                ink.count += 1
                rows[x, default: []].append(y)
                for part in 0..<3 { ink.colour[part] += Double(pixels[at + part]) }
            }
        }
        ink.middles = rows.mapValues { Double($0.reduce(0, +)) / Double($0.count) }
        ink.colour = ink.colour.map { $0 / Double(max(ink.count, 1)) }
        return ink
    }
}
