import Foundation

/// Counts kept from any thread for the probe (Debug builds only count): controllers made and gone, music-core's calls.
final class ProbeCounts: @unchecked Sendable {
    static let shared = ProbeCounts()
    private let lock = NSLock()
    private var counts: [String: Int] = [:]
    private var longest = 0
    private var began: UInt64 = 0
    private var phases: [String] = []
    /// Since the switch began: the main thread's longest stall, and the files served to the web views and the main
    /// thread's time serving them (milliseconds, the last in microseconds).
    private var longestStall = 0
    private var filesServed = 0
    private var serving = 0

    func add(_ key: String, _ by: Int = 1) {
        #if DEBUG
        lock.lock()
        counts[key, default: 0] += by
        lock.unlock()
        #endif
    }

    /// What there is of `key` now, in place of what was counted.
    func set(_ key: String, _ value: Int) {
        #if DEBUG
        lock.lock()
        counts[key] = value
        lock.unlock()
        #endif
    }

    /// A music-core call took this long, in milliseconds, on the core's thread.
    func called(_ milliseconds: Int) {
        #if DEBUG
        lock.lock()
        longest = max(longest, milliseconds)
        lock.unlock()
        #endif
    }

    /// A switch starts now: the phases after it are counted from here.
    func begin() {
        #if DEBUG
        lock.lock()
        began = DispatchTime.now().uptimeNanoseconds
        phases = []
        longestStall = 0
        filesServed = 0
        serving = 0
        lock.unlock()
        #endif
    }

    /// The switch reached `name` (opened in music-core, engraved, drawn, landed, ...): written as `name@ms` since `begin`.
    func mark(_ name: String) {
        #if DEBUG
        lock.lock()
        if began > 0, phases.count < 32 { phases.append("\(name)@\((DispatchTime.now().uptimeNanoseconds - began) / 1_000_000)") }
        lock.unlock()
        #endif
    }

    /// The main thread came `milliseconds` late to a wait (ScreensProbeView): the longest since the switch began is kept.
    func stalled(_ milliseconds: Int) {
        #if DEBUG
        lock.lock()
        longestStall = max(longestStall, milliseconds)
        lock.unlock()
        #endif
    }

    /// A file was served to a web view (BundleSchemeHandler), taking the main thread `microseconds`.
    func served(microseconds: Int) {
        #if DEBUG
        lock.lock()
        filesServed += 1
        serving += microseconds
        lock.unlock()
        #endif
    }

    /// `stall=420 served=96/85`: since the switch began, the main thread's longest stall in milliseconds, and the files
    /// served to the web views with the main thread's time serving them.
    func loadLine() -> String {
        lock.lock()
        defer { lock.unlock() }
        return "stall=\(longestStall) served=\(filesServed)/\(serving / 1000)"
    }

    /// The phases of the last switch, in the order they came.
    func phaseLine() -> String {
        lock.lock()
        defer { lock.unlock() }
        return phases.joined(separator: ",")
    }

    func snapshot() -> [String: Int] {
        lock.lock()
        defer { lock.unlock() }
        return counts
    }

    /// The longest call since the last time it was asked.
    func takeLongestCall() -> Int {
        lock.lock()
        defer { lock.unlock() }
        let value = longest
        longest = 0
        return value
    }
}
