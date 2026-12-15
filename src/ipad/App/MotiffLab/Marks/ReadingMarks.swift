import Foundation

/// A mark «что не так» on notes read from a PDF or photos (v1.6 c-14b3, the 1.6 plan's decision 15, «Как напечатано» step
/// 3), as `check` answers "marks": what the player says the page prints where the reading went wrong, kept with the notes
/// by music-core and used by the next reading of its pages. Its words ("text") are music-core's: «Руки перепутаны, такты
/// 3–4». It changes no note until the pages are read again.
struct ReadingMarkEntry: Identifiable, Equatable, Sendable {
    /// "meter", "key", "clef", "octave", "triplets", "hands" or "badlyRead".
    var kind: String
    var bar: Int
    /// The last bar; a meter or key mark's is its first, as it holds from there on.
    var last: Int
    /// A clef or octave mark's staff, from 1 (the upper); nil for the others.
    var staff: Int? = nil
    var value: String? = nil
    var text: String
    /// One mark of a kind at a bar and staff: music-core keeps one there.
    var id: String { "\(kind)-\(bar)-\(staff ?? 0)" }

    /// The entries of "marks", in bar order as music-core gives them; one without its kind or bars is left out.
    static func all(_ value: Any?) -> [ReadingMarkEntry] {
        (value as? [[String: Any]] ?? []).compactMap { entry in
            guard let kind = entry["kind"] as? String, let bar = (entry["bar"] as? NSNumber)?.intValue else { return nil }
            return ReadingMarkEntry(
                kind: kind, bar: bar, last: (entry["last"] as? NSNumber)?.intValue ?? bar, staff: (entry["staff"] as? NSNumber)?.intValue,
                value: entry["value"] as? String, text: entry["text"] as? String ?? ""
            )
        }
    }

    /// Whether any of its bars is one of `bars`.
    func lies(on bars: ClosedRange<Int>) -> Bool { bar <= bars.upperBound && last >= bars.lowerBound }

    /// `check.unmark`'s fields: the mark by its kind, its first bar and its staff.
    var unmarkFields: [String: Any] {
        var fields: [String: Any] = ["kind": kind, "bar": bar]
        if let staff { fields["staff"] = staff }
        return fields
    }
}

/// What «Что не так?» offers to mark (`check.mark`): a kind, the staff of a clef or an octave sign, and what the page prints.
/// Only the values music-core takes, each said in the interface's language.
struct ReadingMarkChoice: Hashable, Sendable {
    var kind: String
    var staff: Int? = nil
    var value: String? = nil

    /// The kinds in the order the menu offers them.
    static let kinds = ["meter", "key", "clef", "octave", "triplets", "hands", "badlyRead"]
    /// The time signatures offered: the common ones first, then the odd ones.
    static let meters = ["2/4", "3/4", "4/4", "5/4", "6/4", "2/2", "3/8", "6/8", "9/8", "12/8", "5/8", "7/8"]
    /// A key's sharps (above 0) or flats (below 0): none first, then the sharps, then the flats.
    static let fifths = [0, 1, 2, 3, 4, 5, 6, 7, -1, -2, -3, -4, -5, -6, -7]

    /// The marks of `kind` the menu offers: one for hands swapped and a bar read badly, which say nothing more; a clef or
    /// an octave sign on the upper or the lower staff (E-scan-14: always both, as a piano score has).
    static func choices(_ kind: String) -> [ReadingMarkChoice] {
        switch kind {
        case "meter": meters.map { ReadingMarkChoice(kind: kind, value: $0) }
        case "key": fifths.map { ReadingMarkChoice(kind: kind, value: String($0)) }
        case "clef": onStaves(kind, ["treble", "bass"])
        case "octave": onStaves(kind, ["8va", "8vb"])
        case "triplets": ["yes", "no"].map { ReadingMarkChoice(kind: kind, value: $0) }
        default: [ReadingMarkChoice(kind: kind)]
        }
    }

    private static func onStaves(_ kind: String, _ values: [String]) -> [ReadingMarkChoice] {
        [1, 2].flatMap { staff in values.map { ReadingMarkChoice(kind: kind, staff: staff, value: $0) } }
    }

    /// A meter or a key holds from its bar on, until the next of its kind, so its mark has one bar.
    var fromBarOn: Bool { kind == "meter" || kind == "key" }

    /// `check.mark`'s fields over the bars `first` to `last`: a meter or key at `first` alone (E-scan-13).
    func fields(first: Int, last: Int) -> [String: Any] {
        var fields: [String: Any] = ["kind": kind, "bar": first]
        if !fromBarOn, last > first { fields["last"] = last }
        if let staff { fields["staff"] = staff }
        if let value { fields["value"] = value }
        return fields
    }
}
