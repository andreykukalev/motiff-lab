import Foundation

/// The windows a recording's notes are heard in, and how the windows' answers become one list. Pure arithmetic in whole
/// milliseconds of the recording. Transkun hears 16 seconds at once and loses a third of the notes in shorter pieces
/// (the trial of 2026-12-30), so a recording is cut into steps of 13 seconds, and each is heard with 2 seconds before it
/// and 1 after: a note at a seam is heard whole by one window or the other.
struct HearingWindows: Equatable, Sendable {
    static let length = 16_000
    static let step = 13_000
    static let lead = 2_000
    /// How far two windows may differ on the moment of one note: a strike this near a seam is taken from either window,
    /// and once. No hand strikes one key twice within it.
    static let slack = 50

    /// The recording's length.
    let milliseconds: Int

    var count: Int { (max(0, milliseconds) + Self.step - 1) / Self.step }

    /// The sound the window hears, from before the recording's start for the first and past its end for the last.
    static func sound(of window: Int) -> Range<Int> {
        let start = window * step - lead
        return start..<(start + length)
    }

    /// The windows whose steps the stretch touches, within the recording; an empty stretch is its one moment.
    func windows(under stretch: Range<Int>) -> Range<Int> {
        guard count > 0 else { return 0..<0 }
        let first = min(max(0, stretch.lowerBound / Self.step), count - 1)
        let last = min(max(first, (max(stretch.lowerBound + 1, stretch.upperBound) - 1) / Self.step), count - 1)
        return first..<(last + 1)
    }

    /// The window to hear next while the musician looks at the stretch: what is in view, then on to the recording's end,
    /// then back towards its start; nil once every window was heard.
    func next(after heard: Set<Int>, lookingAt stretch: Range<Int>) -> Int? {
        let from = windows(under: stretch).lowerBound
        return (from..<max(from, count)).first { !heard.contains($0) } ?? (0..<from).last { !heard.contains($0) }
    }

    /// The windows' notes as one list in time order, then by key. A note belongs to the window whose step it was struck
    /// in, or to the next one's lead while that window was not heard; one cut by its window's end ends where the next window
    /// hears it end.
    static func joined(_ heard: [Int: [HeardSpan]]) -> [HeardNote] {
        var keys: [Int: Key] = [:]
        for window in heard.keys.sorted() {
            for (key, spans) in Dictionary(grouping: heard[window] ?? [], by: \.note.key) {
                keys[key, default: Key()].take(spans, of: window, alone: heard[window - 1] == nil)
            }
        }
        return keys.values.flatMap(\.notes).sorted { ($0.start, $0.key) < ($1.start, $1.key) }
    }

    /// One key's notes as the windows are gone through in order.
    private struct Key {
        private(set) var notes: [HeardNote] = []
        /// The window that cut the last note, which sounds on in the next one.
        private var cut: Int?

        /// `alone`: the window before was not heard, so what this one heard before its own step counts too.
        mutating func take(_ spans: [HeardSpan], of window: Int, alone: Bool) {
            let seam = window * step
            goOn(spans, of: window, seam: seam)
            for span in spans where span.begins && span.note.start < seam + step + slack && (alone || span.note.start >= seam - slack) {
                if let last = notes.last {
                    guard span.note.start > last.start + slack else { continue }
                    end(at: min(last.end, span.note.start))
                }
                notes.append(span.note)
                cut = span.ends ? nil : window
            }
        }

        /// The last note, cut by the window before, goes on to where this one hears it end.
        private mutating func goOn(_ spans: [HeardSpan], of window: Int, seam: Int) {
            guard let last = notes.last, cut == window - 1 else { return }
            let known = max(last.start, seam)
            guard let same = spans.last(where: { $0.note.start <= known + slack && $0.note.end > known }) else { return }
            end(at: same.note.end)
            cut = same.ends ? nil : window
        }

        private mutating func end(at moment: Int) {
            guard let last = notes.popLast() else { return }
            notes.append(HeardNote(key: last.key, start: last.start, end: max(last.start, moment), velocity: last.velocity))
        }
    }
}
