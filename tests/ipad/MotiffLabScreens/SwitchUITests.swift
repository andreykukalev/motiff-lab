import UIKit
import XCTest

/// PDF | Notes switched again and again (v0.6.4 spec sections 11 and 13): a piece with notes and a scanned-size PDF inside
/// it, opened on its notes, goes to its PDF and back `rounds` times. Each switch must land within `limit` seconds by the
/// app's own clock (from the press to the screen ready: the PDF's pages laid out, or the notes drawn and shown), the app
/// must answer a tap on More in between. Each is timed twice (the lead's decision 3 of 1.12): «shown», the view on screen,
/// live or the notes' last picture (the probe's phase `picture`), and «live», the view ready to take touches; the way to
/// the PDF logs the time the notes' picture took (`snap` to `snapped`). The summary gives each way's medians on its own:
/// before 1.12 its one median was of both ways together, which with as many of each is the quickest switch to the notes
/// (run 47577473137's «median 3788 ms»). Every switch
/// is written down as a SCREEN-SWITCH line with the app's own probe (ScreensProbe, Debug builds): its memory, the
/// controllers alive, the score's renders, music-core's longest call and the phases since the press, so the log shows
/// whether anything piles up. The test's own wait is longer than the app's time: each read of the probe is a query of
/// the whole screen. Runs in the `Screens` scheme only when the runner has `SWITCH_TEST` (`TEST_RUNNER_SWITCH_TEST=1`):
/// the two take about 20 minutes in the workflow's simulator, more than the screenshot walk's job has left.
@MainActor
final class SwitchUITests: XCTestCase {
    private var app: XCUIApplication!
    /// The app's own time for one switch in the workflow's simulator; a freeze guard, not the iPad's time (v0.6.4 review).
    private let limit: TimeInterval = 10

    /// The switch of all views (the modes and Sources, permanent since v0.6.5), as Andrei uses the app.
    func testSwitchWithSources() throws { try asked(); switchAgainAndAgain() }

    /// As above in a library of 15 more pieces with notes and a scanned PDF each, as a player's library is.
    func testSwitchInAFullLibrary() throws { try asked(); switchAgainAndAgain(copies: 15, rounds: 8) }

    private func asked() throws {
        guard ProcessInfo.processInfo.environment["SWITCH_TEST"] != nil else { throw XCTSkip("the switch test runs when asked (SWITCH_TEST)") }
    }

    private func switchAgainAndAgain(copies: Int = 0, rounds: Int = 20) {
        continueAfterFailure = true
        let tag = "sources" + (copies > 0 ? "-library\(copies)" : "")
        XCUIDevice.shared.orientation = .landscapeLeft
        guard let pdf = ScreensPdf.write(name: "Elise-\(tag).pdf", scanned: true) else { return XCTFail("no PDF") }
        let settings = "{\"appearance.theme\" = \"daylight\";}"
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ru)", "-AppleLocale", "ru_RU", "-motiff.settings", settings,
                               "-ml-screens", "-ml-screens-reset", "-ml-screens-both", "-ml-screens-open", pdf.path, "-ml-screens-copies", String(copies)]
        app.launch()
        defer {
            app.terminate()
            XCUIDevice.shared.orientation = .portrait
        }

        guard let opened = until("score", timeout: 120) else {
            print("SCREEN-SWITCH \(tag) never opened: \(probe() ?? "no probe")")
            return XCTFail("the piece did not open on its notes")
        }
        print("SCREEN-SWITCH \(tag) opened in \(ms(opened.seconds)) ms: \(opened.line)")

        // Each way's own times: the switches to the notes and to the PDF are not alike.
        var times: [String: [TimeInterval]] = [:]
        var shownTimes: [String: [TimeInterval]] = [:]
        var snapTimes: [TimeInterval] = []
        var slow = 0
        for round in 1...rounds {
            for (target, button) in [("pdf", pdfButton), ("score", notesButton)] {
                let control = button()
                guard control.waitForExistence(timeout: limit), control.isHittable else {
                    // What stood in its way, for the log: More's popover left open covers the whole bar (run 45844766971).
                    let covered = app.otherElements["PopoverDismissRegion"].exists
                    print("SCREEN-SWITCH \(tag) \(round) \(target): no switch in the bar (exists \(control.exists), popover open \(covered)): \(probe() ?? "no probe")")
                    return XCTFail("round \(round): the switch to \(target) is missing")
                }
                control.tap()
                guard let landed = until(target, timeout: 30) else {
                    print("SCREEN-SWITCH \(tag) \(round) \(target): FROZEN, not ready in 30 s: \(probe() ?? "no answer")")
                    return XCTFail("round \(round): the switch to \(target) did not finish in 30 s")
                }
                let probed = Probe(landed.line)
                let own = probed.switchTimes?.live ?? landed.seconds
                let shown = probed.switchTimes?.shown ?? own
                times[target, default: []].append(own)
                shownTimes[target, default: []].append(shown)
                if own > limit { slow += 1 }
                let answer = answersTap()
                // The notes' picture asked on the way to the PDF (NotesPicture.keep), not waited for: how long WebKit took,
                // from the probe read after the tap where it came after the PDF was ready.
                let after = target == "pdf" && probed.phase("snap") != nil && probed.phase("snapped") == nil ? probe().map(Probe.init) : nil
                let snapping = after ?? probed
                let snap = snapping.phase("snapped").flatMap { end in snapping.phase("snap").map { end - $0 } }
                if let snap { snapTimes.append(snap) }
                let snapped = snap.map { ", picture \(ms($0)) ms" } ?? (snapping.phase("snapfailed") != nil ? ", picture FAILED" : "")
                // Each read of the probe is a query of the whole screen, the web pages' accessibility included: slow reads
                // while the notes drew (run 47620071158) are the test's own load on the app.
                let reads = ", probe reads \(landed.reads) (slowest \(ms(landed.slowest)) ms)"
                print("SCREEN-SWITCH \(tag) \(round) \(target) shown \(ms(shown)) ms, live \(ms(own)) ms\(snapped) (test \(ms(landed.seconds)) ms\(reads)), "
                    + "tap \(answer.words): \((after ?? probed).line)")
                XCTAssertLessThanOrEqual(own, limit, "round \(round): the switch to \(target) took \(ms(own)) ms")
                XCTAssertNotNil(answer.seconds, "round \(round): the app did not answer a tap on More after the switch to \(target) (\(answer.words))")
                // More's popover left open covers the bar's switch: put away, so the rounds after still time their switches.
                if answer.seconds == nil { putAway("\(tag) \(round) \(target)") }
            }
        }
        let line = probe() ?? ""
        let notes = times["score"] ?? [], pdfs = times["pdf"] ?? []
        // The app's memory is the probe's `mem=` in `line` (WebKit's processes are not in it).
        print("SCREEN-SWITCH-SUMMARY \(tag): \(notes.count + pdfs.count) switches; to the notes median shown \(ms(median(shownTimes["score"] ?? []))) ms, "
            + "median live \(ms(median(notes))) ms, quickest live \(ms(notes.min() ?? 0)) ms, slowest live \(ms(notes.max() ?? 0)) ms; "
            + "to the PDF median \(ms(median(pdfs))) ms, slowest \(ms(pdfs.max() ?? 0)) ms; median picture taken \(ms(median(snapTimes))) ms; "
            + "over \(Int(limit)) s: \(slow) (the app's own times); \(line)")
        // The same switches as the speed harness's lines (Speed.swift, docs/performance-baseline.md).
        for (way, target) in [("pdf", "pdf"), ("notes", "score")] {
            Speed.report("view-switch-\(tag).\(way).shown", .viewShown, (shownTimes[target] ?? []).map { $0 * 1000 }, by: "app")
            Speed.report("view-switch-\(tag).\(way).live", .viewLive, (times[target] ?? []).map { $0 * 1000 }, by: "app")
        }
    }

    // MARK: - Helpers

    /// The switch's PDF, in either bar.
    private func pdfButton() -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label == 'PDF'")).firstMatch
    }

    /// The switch's Notes («Ноты», or «Ноты, рабочие» in the switch of all views).
    private func notesButton() -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Ноты'")).firstMatch
    }

    /// Waits until the probe says the screen is shown and ready; how long that took, the probe's line, and how many reads
    /// of the probe it took and the slowest, or nil.
    private func until(_ screen: String, timeout: TimeInterval) -> (seconds: TimeInterval, line: String, reads: Int, slowest: TimeInterval)? {
        let start = Date()
        var reads = 0
        var slowest: TimeInterval = 0
        while Date().timeIntervalSince(start) < timeout {
            let read = Date()
            let line = probe()
            reads += 1
            slowest = max(slowest, Date().timeIntervalSince(read))
            if let line, line.hasPrefix("screen=\(screen) ready=1") {
                return (Date().timeIntervalSince(start), line, reads, slowest)
            }
            Thread.sleep(forTimeInterval: 0.1)
        }
        return nil
    }

    /// More opened and put away again: how long the app took to show its popover, or nil when it did not show it or did
    /// not put it away within 3 s of the tap outside it; and the words for the log, which say which it was and how long
    /// the test's own tap outside took to be made (XCTest waits for the app to be still before it taps).
    private func answersTap() -> (seconds: TimeInterval?, words: String) {
        // The bar's More, not the pill's «⋯» while it has no room (finding 22).
        let more = app.buttons.matching(NSPredicate(format: "label == 'Ещё' AND identifier != 'ml-pill-more'")).firstMatch
        guard more.waitForExistence(timeout: 3), more.isHittable else { return (nil, "NO ANSWER: no More in the bar") }
        let start = Date()
        more.tap()
        let region = app.otherElements["PopoverDismissRegion"]
        guard region.waitForExistence(timeout: 5) else { return (nil, "NO ANSWER: More's popover not open 5 s after the tap") }
        let seconds = Date().timeIntervalSince(start)
        let tapping = Date()
        region.tap()
        let gone = Date()
        while region.exists && Date().timeIntervalSince(gone) < 3 { Thread.sleep(forTimeInterval: 0.1) }
        let outside = "the tap outside made in \(ms(gone.timeIntervalSince(tapping))) ms"
        // A popover still open after its dismiss region was tapped is no answer: it would cover the bar's switch next.
        if region.exists { return (nil, "NO ANSWER: More's popover still open 3 s after \(outside), shown in \(ms(seconds)) ms") }
        return (seconds, "\(ms(seconds)) ms (\(outside))")
    }

    /// More's popover put away after it did not go (`answersTap`): one more tap outside it, and the log says whether
    /// that one did (`switched`: the test, round and way).
    private func putAway(_ switched: String) {
        let region = app.otherElements["PopoverDismissRegion"]
        guard region.exists else {
            print("SCREEN-SWITCH \(switched) popover: gone by itself after the check")
            return
        }
        region.tap()
        let gone = Date()
        while region.exists && Date().timeIntervalSince(gone) < 5 { Thread.sleep(forTimeInterval: 0.1) }
        let how = region.exists ? "still open after a second tap outside" : "put away by a second tap outside"
        print("SCREEN-SWITCH \(switched) popover: \(how): \(probe() ?? "no probe")")
    }

    /// The middle of the times, as the summary has always taken it (SpeedStats).
    private func median(_ times: [TimeInterval]) -> TimeInterval {
        SpeedStats(times).median ?? 0
    }

    private func probe() -> String? {
        let element = app.descendants(matching: .any)["ml-screens-probe"]
        return element.exists ? element.label : nil
    }

    private func ms(_ seconds: TimeInterval) -> Int { Int(seconds * 1000) }
}
