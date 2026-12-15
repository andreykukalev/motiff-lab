import XCTest

// The speed harness (docs/performance.md, docs/performance-baseline.md): the budgets in code, the clock and the polling
// that time an action from the touch to what proves it done, the numbers over several repetitions, and the one line
// each measurement prints. It knows no screen, label or journey: those are the callers' (SpeedUITests), which change with
// the interface while this stays.

/// What an action may take on the iPad (docs/performance.md, «Budgets»): milliseconds; for scrolling, milliseconds of
/// hitches per second of motion (Apple's hitch time ratio).
enum SpeedBudget {
    /// A visible answer to any tap.
    case tap
    /// Scrolling and dragging: hitch time per second of motion.
    case scroll
    /// A panel, sheet or popover with its content.
    case panel
    case pageTurn
    /// A piece from the library to its notes on screen.
    case openPiece
    /// The piece's view switched (notes, PDF, recording): on screen, then answering touches.
    case viewShown
    case viewLive
    case rotation
    /// Play to sound.
    case play
    /// The library's search, per key, in a library of 200 or more pieces.
    case search

    var limit: Int {
        switch self {
        case .tap, .pageTurn, .play, .search: 100
        case .scroll: 5
        case .panel: 150
        case .viewShown: 300
        case .rotation: 500
        case .openPiece, .viewLive: 1000
        }
    }
}

/// Several timings of one action, in milliseconds: the middle one (the upper of the two middle ones for an even count, as
/// the switch test's summary has always taken it), the 90th percentile by nearest rank, the worst.
struct SpeedStats {
    let sorted: [Double]

    init(_ samples: [Double]) {
        sorted = samples.sorted()
    }

    var median: Double? { sorted.isEmpty ? nil : sorted[sorted.count / 2] }

    var p90: Double? {
        guard !sorted.isEmpty else { return nil }
        let rank = Int((Double(sorted.count) * 0.9).rounded(.up))
        return sorted[min(max(rank, 1), sorted.count) - 1]
    }

    var worst: Double? { sorted.last }
}

/// The clock, the waits and the report of the speed tests. Run only when asked (`SPEED_TEST`); an action over its budget
/// fails its test only with `SPEED_ENFORCE` (version 2.0), never in a baseline run (1.19). Both come to the test runner
/// as `TEST_RUNNER_SPEED_TEST` and `TEST_RUNNER_SPEED_ENFORCE` (the iPad workflow's `speed_test` and `speed_enforce`).
@MainActor
enum Speed {
    private static let environment = ProcessInfo.processInfo.environment

    static func asked() throws {
        guard isSet("SPEED_TEST") else { throw XCTSkip("the speed tests run when asked (SPEED_TEST)") }
    }

    static var enforced: Bool { isSet("SPEED_ENFORCE") }

    /// How many times each action is timed: `SPEED_REPEAT`, 5 by default.
    static var repetitions: Int { max(Int(environment["SPEED_REPEAT"] ?? "") ?? 5, 1) }

    private static func isSet(_ name: String) -> Bool {
        !(environment[name] ?? "").isEmpty
    }

    // MARK: - Timing

    /// Seconds on a clock that only goes forward.
    static func now() -> TimeInterval {
        ProcessInfo.processInfo.systemUptime
    }

    /// Milliseconds from `start` (`now()`) until `done` holds, asked again as soon as it answers (each ask is a query of the
    /// app, which sets how finely this can time: `floor`); nil when it did not hold within `timeout` seconds of `start`.
    static func wait(since start: TimeInterval, timeout: TimeInterval = 10, until done: () -> Bool) -> Double? {
        repeat {
            if done() { return (now() - start) * 1000 }
        } while now() - start < timeout
        return nil
    }

    /// Milliseconds from the start of `act` until `done` holds; nil when it did not within `timeout` seconds.
    static func time(timeout: TimeInterval = 10, _ act: () -> Void, until done: () -> Bool) -> Double? {
        let start = now()
        act()
        return wait(since: start, timeout: timeout, until: done)
    }

    /// A tap at the middle of `frame`, a place in the window's points found before the clock starts (so no search of the
    /// screen is timed), and the milliseconds until `done` holds. XCTest makes the tap once the app is idle.
    static func tap(_ frame: CGRect, in app: XCUIApplication, timeout: TimeInterval = 10, until done: () -> Bool) -> Double? {
        let target = place(CGPoint(x: frame.midX, y: frame.midY), in: app)
        return time(timeout: timeout, { target.tap() }, until: done)
    }

    /// A place in the window, given in its points, as XCTest's coordinate (one query of the window's frame).
    static func place(_ point: CGPoint, in app: XCUIApplication) -> XCUICoordinate {
        let window = app.windows.firstMatch
        let frame = window.frame
        return window.coordinate(withNormalizedOffset: CGVector(dx: (point.x - frame.minX) / frame.width, dy: (point.y - frame.minY) / frame.height))
    }

    /// `body` run `repetitions` times, each giving milliseconds or nil when what proves the action done never came: the
    /// timings that came. A repetition that timed out is a `SPEED-MISS <action> <repetition>` line.
    static func samples(_ action: String, _ body: (Int) throws -> Double?) rethrows -> [Double] {
        var taken: [Double] = []
        for repetition in 1...repetitions {
            if let milliseconds = try body(repetition) {
                taken.append(milliseconds)
            } else {
                print("SPEED-MISS \(action) \(repetition): not done in time")
            }
        }
        return taken
    }

    // MARK: - Motion

    /// One finger pressed for a moment and moved fast between two places, given as shares of the window, and let go while
    /// still moving, so a scroll view coasts on as after a flick.
    static func flick(in app: XCUIApplication, from: CGVector, to: CGVector) {
        let window = app.windows.firstMatch
        window.coordinate(withNormalizedOffset: from)
            .press(forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: to), withVelocity: .fast, thenHoldForDuration: 0)
    }

    /// The hitches of `motion` (XCTest's scroll signposts for the finger's drag and the coasting after it), `repetitions`
    /// times, each followed by `back`, not measured, which puts the view back. XCTest prints the numbers itself (`measured
    /// [Hitch Time Ratio (…), ms per s] … values: […]`) and gives no test a way to read them, so this announces them with
    /// `SPEED-HITCHES <action> budget <ms per s>`, and tests/ipad/speed-hitches.awk turns them into SPEED lines and
    /// enforces the budget. XCTest measures once per test method: one call of this per test.
    static func hitches(_ action: String, in test: XCTestCase, motion: @escaping () -> Void, back: @escaping () -> Void) {
        print("SPEED-HITCHES \(action) budget \(SpeedBudget.scroll.limit)")
        let options = XCTMeasureOptions()
        options.invocationOptions = [.manuallyStop]
        options.iterationCount = repetitions
        test.measure(metrics: [XCTOSSignpostMetric.scrollDraggingMetric, XCTOSSignpostMetric.scrollDecelerationMetric], options: options) {
            motion()
            test.stopMeasuring()
            back()
        }
    }

    // MARK: - Report

    /// One line per action: `SPEED <action> <median ms> <p90 ms> budget <ms> <ok|over> worst <ms> n <count> by <clock>`,
    /// `by` the clock that timed it (`app`, the app's own; `test`, the test's, from the touch to what XCTest sees). The
    /// verdict is the 90th percentile's. With no timing `-` stands for the numbers and the verdict is `unmeasured`. With
    /// `SPEED_ENFORCE` an action over its budget or unmeasured fails the test.
    static func report(_ action: String, _ budget: SpeedBudget, _ samples: [Double], by clock: String,
                       file: StaticString = #filePath, line: UInt = #line) {
        let stats = SpeedStats(samples)
        guard let median = stats.median, let p90 = stats.p90, let worst = stats.worst else {
            print("SPEED \(action) - - budget \(budget.limit) unmeasured worst - n 0 by \(clock)")
            if enforced { XCTFail("\(action): not measured", file: file, line: line) }
            return
        }
        let over = p90 > Double(budget.limit)
        print("SPEED \(action) \(ms(median)) \(ms(p90)) budget \(budget.limit) \(over ? "over" : "ok") worst \(ms(worst)) n \(samples.count) by \(clock)")
        if over && enforced {
            XCTFail("\(action): \(ms(p90)) ms at the 90th percentile, over its budget of \(budget.limit) ms", file: file, line: line)
        }
    }

    /// How long XCTest takes here to say that `element`, on the screen already, is there: the least a timing by the test's
    /// clock can show on this screen, `SPEED-FLOOR <where> <median ms> <p90 ms>`.
    static func floor(_ place: String, _ element: XCUIElement) {
        printFloor(place, samples("floor \(place)") { _ in time({}, until: { element.exists }) })
    }

    /// How long XCTest takes here to make a tap at `point` (shares of the window), where a tap does nothing: the part of
    /// every tap's timing that is XCTest's own (it taps once the app is idle and waits for it to be idle again),
    /// `SPEED-FLOOR <where>.tap <median ms> <p90 ms>`.
    static func tapFloor(_ place: String, at point: CGVector, in app: XCUIApplication) {
        let target = app.windows.firstMatch.coordinate(withNormalizedOffset: point)
        printFloor("\(place).tap", samples("floor \(place).tap") { _ in time({ target.tap() }, until: { true }) })
    }

    private static func printFloor(_ name: String, _ samples: [Double]) {
        let stats = SpeedStats(samples)
        print("SPEED-FLOOR \(name) \(stats.median.map(ms) ?? "-") \(stats.p90.map(ms) ?? "-")")
    }

    /// What the tests cannot time without a mark in the app (an `os_signpost` interval, stage 1 of 2.0):
    /// `SPEED-GAP <action> budget <ms>: <why>`.
    static func gap(_ action: String, _ budget: SpeedBudget, _ why: String) {
        print("SPEED-GAP \(action) budget \(budget.limit): \(why)")
    }

    private nonisolated static func ms(_ milliseconds: Double) -> String {
        String(Int(milliseconds.rounded()))
    }
}
