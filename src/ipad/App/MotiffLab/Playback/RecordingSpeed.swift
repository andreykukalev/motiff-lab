import Foundation

/// How fast a recording plays, in whole percent of its own speed: a recording has no tempo to be a share of, and its
/// original keeps percents (`RecordingWorkKeeper`). `RecordingPlayer.tempo`; the notes' tempo is `TempoSetting`.
@MainActor
final class RecordingSpeed: ObservableObject {
    /// The slowest and the fastest; an original may start higher (music-core's `Limits.speeds`).
    static let range = 25...150
    /// The recording's own.
    static let own = 100
    /// The speeds its popover offers (kit rules, «Скорость» of a recording; canvas ZV-37).
    static let choices = [25, 50, 75, 100, 125]

    /// Held within `range`; the player hears of a change once (`changed`).
    @Published var percent = RecordingSpeed.own {
        didSet {
            let clamped = min(Self.range.upperBound, max(Self.range.lowerBound, percent))
            // Out of range: setting the clamped value runs this again, which tells the player once.
            if clamped != percent {
                percent = clamped
                return
            }
            if percent != told {
                told = percent
                changed?(percent)
            }
        }
    }

    /// The percent the player was last told, so a value clamped back to it is not sent again.
    private var told = RecordingSpeed.own
    /// Sets the speed heard (set by the player).
    var changed: (@MainActor (Int) -> Void)?
}
