import XCTest

// The speed harness (docs/performance.md, docs/performance-baseline.md): the budgets in code, XCTest's measuring of the
// app's own intervals (its signposts) and of scrolling's hitches over several repetitions, and the lines that announce
// them for tests/ipad/speed-hitches.awk. It knows no screen, label or journey: those are the callers' (SpeedUITests),
// which change with the interface while this stays.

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
        case .rotation: 500
        case .openPiece: 1000
        }
    }
}

/// An action timed by the app's own clock: the interval it is marked with in the app (Platform/PolkaSpeed.swift,
/// by its name), the name it gets in the report and its budget.
struct SpeedMark {
    let action: String
    let signpost: String
    let budget: SpeedBudget
}

/// The waits and the report of the speed tests. Run only when asked (`SPEED_TEST`); an action over its budget fails the
/// run only with `SPEED_ENFORCE` (version 2.0), never in a baseline run (1.19). Both come to the test runner as
/// `TEST_RUNNER_SPEED_TEST` and `TEST_RUNNER_SPEED_ENFORCE` (the iPad workflow's `speed_test` and `speed_enforce`); the
/// verdicts are tests/ipad/speed-hitches.awk's, as XCTest prints the numbers only to the log.
@MainActor
enum Speed {
    private static let environment = ProcessInfo.processInfo.environment

    /// The subsystem and category of the app's speed signposts (`PolkaSpeed` in the app): the two must stay the same.
    static let subsystem = "lab.motiff"
    static let category = "speed"

    static func asked() throws {
        guard isSet("SPEED_TEST") else { throw XCTSkip("the speed tests run when asked (SPEED_TEST)") }
    }

    /// How many times each action is timed: `SPEED_REPEAT`, 5 by default.
    static var repetitions: Int { max(Int(environment["SPEED_REPEAT"] ?? "") ?? 5, 1) }

    private static func isSet(_ name: String) -> Bool {
        !(environment[name] ?? "").isEmpty
    }

    // MARK: - Waiting

    /// Seconds on a clock that only goes forward.
    static func now() -> TimeInterval {
        ProcessInfo.processInfo.systemUptime
    }

    /// Whether `done` held within `timeout` seconds of `start` (`now()`), asked again as soon as it answers (each ask is a
    /// query of the app).
    static func wait(since start: TimeInterval, timeout: TimeInterval = 10, until done: () -> Bool) -> Bool {
        repeat {
            if done() { return true }
        } while now() - start < timeout
        return false
    }

    // MARK: - The app's own clock

    /// The app's own timing of an action, `repetitions` times: the intervals of `marks` the app draws while `act` runs and
    /// until `done` holds (within `timeout` seconds; a repetition where it never came is a `SPEED-MISS <actions>
    /// <repetition>` line) and `settle` seconds more, for an interval that ends a moment after its answer shows, each
    /// followed by `back`, not measured, which puts the screen back for the next. XCTest records
    /// the intervals (XCTOSSignpostMetric) and prints their durations itself (`measured [Duration (<signpost>), s] …
    /// values: […]`), giving no test a way to read them, so this announces each with `SPEED-SIGNPOST <action> <signpost>
    /// budget <ms>`, and tests/ipad/speed-hitches.awk turns them into `SPEED … by app` lines and enforces the budgets. Each
    /// repetition should draw each interval once. XCTest measures once per test method: one call of this, or of `hitches`,
    /// per test. It runs once more than asked and leaves the first run out: with `fromTheFirst` that run does nothing, so
    /// the action's first time in the app is counted too.
    static func signposts(_ marks: [SpeedMark], in test: XCTestCase, timeout: TimeInterval = 10, settle: TimeInterval = 0,
                          fromTheFirst: Bool = false, act: @escaping () -> Void, until done: @escaping () -> Bool, back: @escaping () -> Void) {
        for mark in marks { print("SPEED-SIGNPOST \(mark.action) \(mark.signpost) budget \(mark.budget.limit)") }
        let metrics: [XCTMetric] = marks.map { XCTOSSignpostMetric(subsystem: subsystem, category: category, name: $0.signpost) }
        let actions = marks.map(\.action).joined(separator: ",")
        let options = XCTMeasureOptions()
        options.invocationOptions = [.manuallyStop]
        options.iterationCount = repetitions
        var repetition = 0
        test.measure(metrics: metrics, options: options) {
            repetition += 1
            if fromTheFirst, repetition == 1 { return test.stopMeasuring() }
            let start = now()
            act()
            if !wait(since: start, timeout: timeout, until: done) { print("SPEED-MISS \(actions) \(repetition): not done in time") }
            Thread.sleep(forTimeInterval: settle)
            test.stopMeasuring()
            back()
        }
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

    /// What the tests cannot time without a mark in the app, or a device: `SPEED-GAP <action> budget <ms>: <why>`.
    static func gap(_ action: String, _ budget: SpeedBudget, _ why: String) {
        print("SPEED-GAP \(action) budget \(budget.limit): \(why)")
    }
}
