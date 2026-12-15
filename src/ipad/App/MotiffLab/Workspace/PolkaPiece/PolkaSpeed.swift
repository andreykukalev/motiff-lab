import Foundation
import os

/// The speed marks of the piece screen and the library (docs/performance.md, docs/performance-baseline.md «Needs a
/// signpost in the app»): `os_signpost` intervals under the app's subsystem and the category «speed», which
/// `XCTOSSignpostMetric` and Instruments read by name. Each interval begins where the action is taken and ends where its
/// answer is on the screen, as near as the app sees it; what it cannot see is said at the name.
enum PolkaSpeed {
    /// A tap on the notes to the sound's position or the place drawn.
    static let tap: StaticString = "tap"
    /// A panel asked for to its first frame.
    static let panelFirstFrame: StaticString = "panel.first-frame"
    /// A page turn asked for (the strip, a button, VoiceOver) to the pages in view reported.
    static let pageTurn: StaticString = "page-turn"
    /// The screen's shape changed to the notes back at the place in view.
    static let rotation: StaticString = "rotation.blank-frame"
    /// Play to the player playing (the engine's first buffer is not seen from here).
    static let playSound: StaticString = "play.sound"
    /// The library's list made again for a key typed in its search (or a filter, the order, the pieces changed) to the
    /// list on the screen.
    static let librarySearch: StaticString = "library-search"
    /// The library's screen (launch, «Библиотека» on the piece screen) to its first frame.
    static let libraryFirstFrame: StaticString = "library.first-frame"

    private static let signposter = OSSignposter(subsystem: Bundle.main.bundleIdentifier ?? "MotiffLab", category: "speed")

    /// Begins an interval; end it with `end` and the same name.
    static func begin(_ name: StaticString) -> OSSignpostIntervalState {
        signposter.beginInterval(name, id: signposter.makeSignpostID())
    }

    static func end(_ name: StaticString, _ state: OSSignpostIntervalState) {
        signposter.endInterval(name, state)
    }

    /// An interval from now to the next turn of the main queue, when what was asked is drawn.
    @MainActor static func untilDrawn(_ name: StaticString) {
        let state = begin(name)
        DispatchQueue.main.async { end(name, state) }
    }
}
