import Foundation
import os

/// The speed marks of the piece screen and the library (docs/performance.md, docs/performance-baseline.md «2.0 stage
/// 1»): `os_signpost` intervals under the subsystem `lab.motiff` and the category «speed», which
/// `XCTOSSignpostMetric` (tests/ipad/MotiffLabScreens/Speed.swift names the same two) and Instruments read by name. Each
/// interval begins where the action is taken and ends where its answer is on the screen, as near as the app sees it; what
/// it cannot see is said at the name.
enum PolkaSpeed {
    /// A tap on the notes to the sound's position or the place drawn.
    static let tap: StaticString = "tap"
    /// A panel, «Ещё» or «Что делает касание» asked for to its first frame.
    static let panelFirstFrame: StaticString = "panel.first-frame"
    /// The speed's number tapped to its popover's first frame (it took the place of the panel «Скорость»).
    static let speedPopoverFirstFrame: StaticString = "speed-popover.first-frame"
    /// A page turn asked for (the strip, a button, VoiceOver) to the pages in view reported, a PDF's to its pages at rest.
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
    /// A piece tapped in the library to its first pages on its screen, where they land (`beginOpening`, `endOpening` in
    /// `ScoreController.land`).
    static let openPiece: StaticString = "open-piece"
    /// A step of the recording's wave closer or farther (a button, «Вся запись») to the wave drawn at the new scale.
    static let zoom: StaticString = "zoom"
    /// The piece's notes and one of its recordings changed places: a recording chosen among the materials to its Play
    /// able to answer (`beginOpening`, `endOpening` in `PolkaRecordingSession.appeared`), or the notes chosen to the notes back
    /// on the screen; «PDF | Ноты» to the PDF's pages at rest (`PolkaPdfSession`) or to the notes back.
    static let viewSwitch: StaticString = "view-switch"
    /// «Вся пьеса» shown, or its room or notes changed, to its picture on the screen: engraved whole and drawn.
    /// One that fails, or is given up for another room or other notes, never ends.
    static let wholePicture: StaticString = "whole-piece.picture"
    /// A file that came from another app or «Файлы» (or the sound taken from a video) to the dialog that asks where it
    /// goes, or says why it cannot be opened, on the screen.
    static let intakeChoice: StaticString = "intake-choice"
    /// «Звук из видео» shown to the first of the video's wave drawn (the rest of a long video's is read after).
    static let videoFirstWave: StaticString = "video.first-wave"

    /// A fixed name, not the bundle's identifier, which each Mac's signing may change: the speed tests name it.
    private static let signposter = OSSignposter(subsystem: "lab.motiff", category: "speed")
    /// The opening under way, with its name: begun by the library as a piece is tapped, or by the piece's materials as
    /// a recording is chosen, and ended by the screen that opens.
    @MainActor private static var opening: (name: StaticString, state: OSSignpostIntervalState)?

    /// Begins an interval; end it with `end` and the same name.
    static func begin(_ name: StaticString) -> OSSignpostIntervalState {
        signposter.beginInterval(name, id: signposter.makeSignpostID())
    }

    static func end(_ name: StaticString, _ state: OSSignpostIntervalState) {
        signposter.endInterval(name, state)
    }

    /// Begins the interval of a piece opening (or, by its name, of a recording of the piece opening over its notes), in
    /// place of one that never ended (a piece that did not open); the Debug probe's phases count from here
    /// (`ProbeCounts`: read, engraved, the screen, its web view, drawn, landed), which the speed test prints for each
    /// opening.
    @MainActor static func beginOpening(_ name: StaticString = openPiece) {
        ProbeCounts.shared.begin()
        ProbeCounts.shared.mark("tap")
        opening = (name, begin(name))
    }

    /// Ends the interval of an opening, if one is under way: its pages are drawn, or its recording can play.
    @MainActor static func endOpening() {
        guard let (name, state) = opening else { return }
        opening = nil
        end(name, state)
    }

    /// An interval from now to the next turn of the main queue, when what was asked is drawn.
    @MainActor static func untilDrawn(_ name: StaticString) {
        let state = begin(name)
        DispatchQueue.main.async { end(name, state) }
    }
}
