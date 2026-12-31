import Foundation

/// The segment of a recording a musician picks up by ear (brief 4.13.10; canvas B-145, B-146), in whole milliseconds: its
/// start and its end, the end open between «Отсюда» and «Досюда». Only the rules of its two edges, with no sound:
/// `RecordingPlayer` owns the segment and decides what plays and goes round.
struct RecordingSegment: Equatable, Sendable {
    var start: Int
    /// Nil while only «Отсюда» was pressed.
    var end: Int?

    enum Edge: Sendable {
        case start, end
    }

    /// «Чуть раньше» and «Чуть позже» move an edge by a tenth of a second (B-146).
    static let step = 100
    /// E-recloop-3: the edges come no nearer than one step, so a segment is never empty or turned inside out.
    static let least = 100

    /// The stretch that plays and loops, in milliseconds; nil while the end is open.
    var range: Range<Double>? {
        guard let end, end > start else { return nil }
        return Double(start)..<Double(end)
    }

    /// The same in whole milliseconds.
    var whole: Range<Int>? {
        end.flatMap { $0 > start ? start..<$0 : nil }
    }

    /// «Отсюда»: a segment from the moment the sound is at, its end open. E-recloop-1: at the recording's very end it
    /// starts the least segment before it, so «Досюда» has room.
    static func from(_ at: Int, length: Int) -> RecordingSegment {
        RecordingSegment(start: min(max(0, at), max(0, length - least)), end: nil)
    }

    /// «Досюда»: the segment from its start to the moment the sound is at; with no start yet, from the recording's
    /// (E-recloop-2: pressed with the sound before the start, the two moments make the segment in the order of time).
    static func until(_ at: Int, after segment: RecordingSegment?, length: Int) -> RecordingSegment {
        between(segment?.start ?? 0, at, length: length)
    }

    /// The segment between two moments given in any order (drawn by a finger), within the recording. E-recloop-3: shorter
    /// than the least, its end goes later to make it, and at the recording's end its start earlier.
    static func between(_ one: Int, _ other: Int, length: Int) -> RecordingSegment {
        let whole = max(0, length)
        var start = min(max(0, min(one, other)), whole)
        var end = min(max(0, max(one, other)), whole)
        if end - start < least {
            end = min(whole, start + least)
            start = max(0, end - least)
        }
        return RecordingSegment(start: start, end: end)
    }

    /// An edge moved by `milliseconds`, earlier when negative. E-recloop-4: it stops at the recording's start or end and
    /// the least segment from the other edge, which never moves; an open end has nothing to move.
    func moved(_ edge: Edge, by milliseconds: Int, length: Int) -> RecordingSegment {
        var next = self
        switch edge {
        case .start:
            next.start = min(max(0, start + milliseconds), max(0, (end ?? length) - Self.least))
        case .end:
            guard let end else { return self }
            next.end = max(min(length, end + milliseconds), min(length, start + Self.least))
        }
        return next
    }

    /// The segment as a recording `length` long holds it: one read back from where it was kept, whatever its numbers.
    func within(_ length: Int) -> RecordingSegment {
        end.map { Self.between(start, $0, length: length) } ?? Self.from(start, length: length)
    }
}

extension RecordingSegment {
    /// The tenths of a second past a moment's whole second, for the exact time of an edge, «0:12,4» (B-146).
    static func tenth(of moment: Int) -> Int {
        max(0, moment) % 1000 / 100
    }

    /// A stretch's length in whole seconds and a tenth, from its ends as their exact times write them (`tenth(of:)`):
    /// «0:12,4–0:25,8» is 13 and 4, «13,4 с» (R-01), so the length and the ends add up (the stage 2 screens check, S8).
    static func length(from start: Int, to end: Int) -> (seconds: Int, tenth: Int) {
        let tenths = max(0, max(0, end) / 100 - max(0, start) / 100)
        return (tenths / 10, tenths % 10)
    }

    /// That length as a moment, in milliseconds of whole tenths, for a length written as a time, «1:05,4».
    static func lengthMoment(from start: Int, to end: Int) -> Int {
        let whole = Self.length(from: start, to: end)
        return whole.seconds * 1000 + whole.tenth * 100
    }
}
