import WebKit
import XCTest

@testable import MotiffLab

/// The notes in a room made narrower (a panel beside them): they are laid out before the first frame in it, so nothing
/// flashes (#1387, E-paper-32). WebKit tells the page `resize` only after that frame; Chromium before it, so only here.
@MainActor
final class ScorePageNewRoomTests: XCTestCase {
    /// One engraved page with nothing on it.
    private static let engraved = #"<svg viewBox="0 0 2100 2970" width="2100px" height="2970px" xmlns="http://www.w3.org/2000/svg"></svg>"#

    /// Notes what the page knew as each frame in a new room was to be painted, and as `resize` came: "frame" with the notes
    /// already on their way to their new size, "late" without. Watches after the page's own watcher, so it sees what that did.
    private static let watch = """
        window.seenRoom = [];
        const ready = () => document.getElementById("moving") === null ? "late" : "frame";
        const wide = () => document.documentElement.clientWidth;
        let width = wide();
        new ResizeObserver(() => { if (wide() !== width) { width = wide(); seenRoom.push(ready()); } }).observe(document.documentElement);
        window.addEventListener("resize", () => seenRoom.push("resize"));
        true;
        """

    func testTheNotesAreLaidOutBeforeTheFirstFrameInANewRoom() async throws {
        let shown = try await ScorePageOnScreen.offering(.show)
        let view = try XCTUnwrap(shown.window.subviews.compactMap { $0 as? WKWebView }.first)
        try await shown.page.call(.show, ["pages": [Self.engraved, Self.engraved], "timemap": [Any]()])
        _ = try await view.evaluateJavaScript(Self.watch)
        func seen() async -> [String] { (try? await view.evaluateJavaScript("window.seenRoom")) as? [String] ?? [] }

        view.frame.size.width = 704
        var told = await seen()
        // Mostly the frame comes first and `resize` after it; under load WebKit may tell `resize` first, so both are waited for.
        for _ in 0..<100 where !told.contains("resize") || told.count < 2 {
            try await Task.sleep(for: .milliseconds(100))
            told = await seen()
        }
        print("A new room, as the page saw it:", told)
        XCTAssertEqual(told.filter { $0 != "resize" }, ["frame"], "\(told)")
    }
}
