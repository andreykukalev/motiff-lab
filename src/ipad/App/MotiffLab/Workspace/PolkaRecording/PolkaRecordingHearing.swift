import Foundation

/// When the iPad listens to the open recording for its notes: for the keyboard, the hints and the dots at the sounds' starts, only while
/// the app is active and the recording is what the screen shows. Under the library, or with another piece on the screen, it rests, and goes
/// on from where it was.
@MainActor
final class PolkaRecordingHearing {
    /// Why it rests.
    enum Away {
        /// The app is not the active one.
        case app
        /// The recording is under the library or another piece, or its screen has gone.
        case screen
    }

    /// The keyboard under the wave, and the hints to the segment.
    let keys = RecordingSoundingKeys()
    let hints = RecordingHints()
    private let sounds: PolkaRecordingSounds
    private var away: Set<Away> = []

    init(sounds: PolkaRecordingSounds) {
        self.sounds = sounds
    }

    /// The recording's sound has opened: all three hear it by the same `notes`.
    func take(_ notes: RecordingNotes) {
        keys.take(notes)
        hints.take(notes)
        sounds.take(notes)
    }

    func rest(_ why: Away) {
        guard away.insert(why).inserted, away.count == 1 else { return }
        keys.rest()
        hints.rest()
        sounds.rest()
    }

    /// `why` is over; the hearing goes on once nothing else keeps it.
    func wake(_ why: Away) {
        guard away.remove(why) != nil, away.isEmpty else { return }
        keys.wake()
        hints.wake()
        sounds.wake()
    }
}
