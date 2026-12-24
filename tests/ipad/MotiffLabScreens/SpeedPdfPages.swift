import XCTest

/// A PDF's screen among the speed tests (SpeedUITests, whose launch and report these are).
extension SpeedUITests {
    /// The shelf's arrow forward in a PDF of a hundred printed pages, two in view, until the next pages are reported
    /// and at rest (`page-turn`, which may end a moment after the probe says the pages), each turn to a page not seen before.
    func testPdfPageTurn() throws {
        try session(.landscapeLeft, ["-ml-screens-reset", "-ml-screens-pdf", "100"]) { walk in
            try walk.until("the PDF's first pages", timeout: 60) { $0.screen == "pdf" && $0.ready && $0["of"] == "100" }
            let forward = walk.button("Вперёд")
            var pages: String?
            Speed.signposts([SpeedMark(action: "page-turn.pdf100", signpost: "page-turn", budget: .pageTurn)], in: self, settle: 0.5, act: {
                pages = walk.probe()?["page"]
                forward.tap()
            }, until: {
                walk.probe().map { $0["page"] != pages } ?? false
            }, back: { walk.pause(0.5) })
            Speed.gap("page-turn.pdf100.ink", .pageTurn, "PDFKit draws a page's ink after the page is in view, on its own threads: no mark of its end, the iPad's own check")
        }
    }
}
