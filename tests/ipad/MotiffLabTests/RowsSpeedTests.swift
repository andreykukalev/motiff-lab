import WebKit
import XCTest

@testable import MotiffLab

/// A measurement before #1347 is built, not a test to keep: how long a long piece takes to be laid out by the lines given to
/// Verovio and to be shown by the score page. The piece is the example four times over: 424 bars and 3600 notes, as much as
/// a waltz of ten pages. The lines begin with OPEN-AND-ENGRAVE because the workflow prints those.
@MainActor
final class RowsSpeedTests: XCTestCase {
    private var window: UIWindow?

    override func tearDown() async throws {
        window = nil
    }

    func testHowLongTheLinesOfALongPieceTake() async throws {
        let example = try XCTUnwrap(KitPiece.example)
        for (name, data) in [("example", example.data), ("long", try fourTimes(example.data))] {
            try await measure(name, data)
        }
    }

    /// Which bars begin the example's lines on pages of these widths: «К Элизе» must have 19 lines on the iPad's own Verovio.
    func testWhichWidthGivesTheExampleItsLines() async throws {
        let example = try XCTUnwrap(KitPiece.example)
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        defer { _ = MusicCore.close(piece: piece.id) }
        let id = piece.id
        for width in [2100, 2000, 1950, 1900, 1850, 1800] {
            for even in [true, false] {
                let options = Engraver.a4(evenBars: even)
                    .replacingOccurrences(of: "\"pageWidth\":2100", with: "\"pageWidth\":\(width)")
                    .replacingOccurrences(of: "\"pageHeight\":2970", with: "\"pageHeight\":\(width * 297 / 210)")
                let pages = try await MusicCore.run { Engraver.engrave(piece: id, title: "Für Elise", options: options) }.get().pages
                let lines = pages.map { page in
                    page.components(separatedBy: "class=\"system\"").dropFirst().map { $0.components(separatedBy: "class=\"measure\"").count - 1 }
                }
                print("OPEN-AND-ENGRAVE width \(width) even \(even): \(lines.joined().count) lines, \(lines)")
            }
        }
    }

    private func measure(_ name: String, _ data: Data) async throws {
        var opened: OpenPiece?
        var open: [Double] = []
        for _ in 0..<3 {
            if let last = opened { _ = MusicCore.close(piece: last.id) }
            let start = now()
            opened = try await OpenPiece.open(fileName: "piece.musicxml", data: data, language: "en", title: "Piece").get()
            open.append(now() - start)
        }
        let piece = try XCTUnwrap(opened)
        defer { _ = MusicCore.close(piece: piece.id) }
        say(name, "open and engrave, auto", open)

        let id = piece.id
        var notation: [Double] = []
        var mei = ""
        for _ in 0..<3 {
            let start = now()
            mei = await MusicCore.run { facadeObject(PieceCore(piece: id).send(.notation, "{\"title\": \"Piece\"}"))?["mei"] as? String ?? "" }
            notation.append(now() - start)
        }
        say(name, "notation", notation)

        let page = try await loadedScore()
        for (lines, bars) in [("auto", 0), ("6 bars a line", 6), ("4 bars a line", 4)] {
            let options = bars == 0 ? Engraver.a4(evenBars: false) : Engraver.a4(evenBars: false).replacingOccurrences(of: "\"breaks\":\"auto\"", with: "\"breaks\":\"encoded\"")
            let broken = bars == 0 ? mei : Self.broken(mei, every: bars)
            XCTAssertTrue(bars == 0 || options.contains("encoded"))
            var parts: [[Double]] = [[], [], []]
            var pages: [String] = []
            var timemap = ""
            for _ in 0..<3 {
                let made = await MusicCore.run { () -> (load: Double, svg: Double, map: Double, pages: [String], timemap: String) in
                    let engraver = Engraver()
                    engraver.setOptions(options)
                    let start = ProcessInfo.processInfo.systemUptime
                    _ = engraver.load(broken)
                    let loaded = ProcessInfo.processInfo.systemUptime
                    let svgs = (1...max(engraver.pageCount, 1)).map { engraver.svg(page: $0) }
                    let drawn = ProcessInfo.processInfo.systemUptime
                    let map = engraver.timemap()
                    return (loaded - start, drawn - loaded, ProcessInfo.processInfo.systemUptime - drawn, svgs, map)
                }
                parts[0].append(made.load)
                parts[1].append(made.svg)
                parts[2].append(made.map)
                (pages, timemap) = (made.pages, made.timemap)
            }
            say(name, "\(lines), \(pages.count) pages: load", parts[0])
            say(name, "\(lines): svg", parts[1])
            say(name, "\(lines): timemap", parts[2])
            try await show(name, lines, pages, timemap, on: page)
        }
    }

    /// The pages shown: in the page's own clock its reading of them, `show` and the paint after it, and from Swift the whole.
    private func show(_ name: String, _ lines: String, _ pages: [String], _ timemap: String, on page: WKWebView) async throws {
        var times: [String: [Double]] = [:]
        for _ in 0..<4 {
            let start = now()
            let map = try JSONSerialization.jsonObject(with: Data(timemap.utf8))
            let answer = try await page.callAsyncJavaScript("""
                const from = performance.now();
                motiff.pageView({ turning: "pages", size: "two" });
                const box = document.createElement("div");
                box.innerHTML = data.pages.join("");
                const parsed = performance.now();
                motiff.show(data);
                const shown = performance.now();
                await new Promise((done) => requestAnimationFrame(() => setTimeout(done)));
                const painted = performance.now();
                motiff.layout();
                const again = performance.now();
                return { parse: parsed - from, show: shown - parsed, paint: painted - shown, layoutAgain: again - painted };
                """, arguments: ["data": ["pages": pages, "timemap": map]], contentWorld: .page)
            times["swift to swift", default: []].append(now() - start)
            for (key, value) in try XCTUnwrap(answer as? [String: Double]) { times[key, default: []].append(value / 1000) }
        }
        for (key, values) in times.sorted(by: { $0.key < $1.key }) { say(name, "\(lines): page \(key)", values) }
    }

    private func now() -> Double { ProcessInfo.processInfo.systemUptime }

    private func say(_ name: String, _ what: String, _ seconds: [Double]) {
        print("OPEN-AND-ENGRAVE \(name) · \(what): \(seconds.map { String(Int(($0 * 1000).rounded())) }.joined(separator: " ")) ms")
    }

    /// The example's bars four times over.
    private func fourTimes(_ data: Data) throws -> Data {
        let text = String(decoding: data, as: UTF8.self)
        let first = try XCTUnwrap(text.range(of: "<measure "))
        let last = try XCTUnwrap(text.range(of: "</measure>", options: .backwards))
        let bars = String(text[first.lowerBound..<last.upperBound])
        return Data((text[..<first.lowerBound] + String(repeating: bars, count: 4) + text[last.upperBound...]).utf8)
    }

    /// `mei` with a line begun at every `every`th bar and a page at every fifth line.
    private static func broken(_ mei: String, every: Int) -> String {
        let parts = mei.components(separatedBy: "<measure ")
        return parts.enumerated().map { index, part in
            guard index > 0 else { return part }
            let bar = index - 1
            guard bar > 0, bar % every == 0 else { return "<measure " + part }
            return (bar / every % 5 == 0 ? "<pb/>" : "<sb/>") + "<measure " + part
        }.joined()
    }

    private func loadedScore() async throws -> WKWebView {
        let (_, window) = try await ScorePageOnScreen.offering(.show)
        self.window = window
        return try XCTUnwrap(window.subviews.compactMap { $0 as? WKWebView }.first)
    }
}
