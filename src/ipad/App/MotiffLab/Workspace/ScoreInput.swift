import UIKit
import WebKit

/// ScoreController's part of the input on the page (#479 item 18): who writes, chooses and scrolls (InputRules), as the pen's
/// gesture, the scroll view and the page are told it, the stylus writing or not (ScoreStylus decides, PenModel keeps it);
/// the mode as the page has it; where the place's handles and the cursor are on the screen.
extension ScoreController {
    /// Who writes, chooses and scrolls (InputRules): the pen's gesture and the scroll view take the pointers the rules give
    /// them, and the page is told how a finger and the stylus choose and tap.
    func applyInput() {
        #if DEBUG
        let writers: Set<InputRules.Pointer> = penModel.penOn ? (ScreensHook.finger != nil ? [.stylus, .finger] : [.stylus]) : []
        #else
        let writers: Set<InputRules.Pointer> = penModel.penOn ? [.stylus] : []
        #endif
        let rules = InputRules(writers: writers, colour: penModel.pen.colouring?.rawValue, placeHandles: placeHandles)
        ink.apply(rules)
        guard shown else { return }
        Task { await scorePage.send(.input, rules.page) }
    }

    /// The stylus writes on the notes now, or no longer (PenModel.penOn): who takes a touch follows.
    func penTurned(_ on: Bool) {
        // Not on notes that are not the written ones, a guitar version or another key (ScoreKey.swift `penRefusal`):
        // turned off again at once, which comes back here.
        if penRefused(on) { return }
        applyInput()
    }

    /// Handles, given in the document's pixels, where they are on the screen now, in the web view's coordinates.
    func inView(_ spots: [CGPoint]) -> [CGPoint] {
        let zoom = webView.scrollView.zoomScale
        return spots.map { webView.scrollView.convert(CGPoint(x: $0.x * zoom, y: $0.y * zoom), to: webView) }
    }

    /// The playheads' handles, given in the document's pixels, where they are on the screen now, in the web view's
    /// coordinates.
    func inView(_ grips: [HeadGrip]) -> [HeadGrip] {
        grips.map { grip in
            let ends = inView([grip.top, grip.bottom])
            return HeadGrip(top: ends[0], bottom: ends[1])
        }
    }

    /// An area given in the document's pixels, where it is on the screen now, in the web view's coordinates.
    func inView(_ area: CGRect) -> CGRect {
        let corners = inView([area.origin, CGPoint(x: area.maxX, y: area.maxY)])
        return CGRect(x: corners[0].x, y: corners[0].y, width: corners[1].x - corners[0].x, height: corners[1].y - corners[0].y)
    }

    /// The mode as the page has it.
    func sendMode() {
        guard shown else { return }
        Task { await sendModeNow() }
    }

    func sendModeNow() async {
        await scorePage.send(.mode, ["name": mode.rawValue])
    }
}
