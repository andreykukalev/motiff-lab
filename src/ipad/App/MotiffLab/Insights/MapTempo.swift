import Foundation

/// The piece's tempo as music-core's `tempo` answer gives it (`TempoProfile`, contract 12): the usual tempo, whether the
/// app worked it out, and where it changes.
struct MapTempo: Sendable, Equatable {
    struct Change: Sendable, Equatable {
        var firstBar: Int
        var lastBar: Int
        /// The change in the player's language, as Insights says it.
        var text: String
    }

    /// Quarter notes a minute, rounded; nil when the piece gives no tempo at all.
    var quarterNotesPerMinute: Int?
    /// The tempo was worked out from a recording's notes rather than written.
    var inferred = false
    var changes: [Change] = []

    init(quarterNotesPerMinute: Int?, inferred: Bool = false, changes: [Change] = []) {
        self.quarterNotesPerMinute = quarterNotesPerMinute
        self.inferred = inferred
        self.changes = changes
    }

    /// The `tempo` answer: "usual" in tenths of a quarter note a minute, null for none; "changes" each with its bars and text.
    init?(answer: String) {
        guard let object = facadeObject(answer), object["error"] == nil else { return nil }
        quarterNotesPerMinute = (object["usual"] as? NSNumber).map { Int(($0.doubleValue / 10).rounded()) }
        inferred = object["inferred"] as? Bool ?? false
        changes = (object["changes"] as? [[String: Any]] ?? []).map {
            Change(firstBar: ($0["firstBar"] as? NSNumber)?.intValue ?? 0, lastBar: ($0["lastBar"] as? NSNumber)?.intValue ?? 0,
                   text: $0["text"] as? String ?? "")
        }
    }
}
