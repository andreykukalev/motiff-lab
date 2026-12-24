import Foundation

/// A bar a scan or a transcription is unsure of, for one reason (facade `check`, 0018 section 9).
struct CheckFlagEntry: Equatable, Sendable {
    var bar: Int
    var reason: String
    /// The reason's short name in the piece's language: "Bar too long".
    var name: String
    /// What the reason means and what to look for, in the piece's language.
    var text: String
    var resolved: Bool
    /// The bar's span, or nil for a bar the piece does not reach.
    var span: Range<Double>?
}

/// The notes of a recording's bar whose length is uncertain (facade `check` "lengths", #352): worked out, never saved, and
/// apart from the flags, since a length can be wrong where the pitch and the start are right.
struct UncertainLengthsEntry: Identifiable, Equatable, Sendable {
    var bar: Int
    var noteIds: [String]
    /// The reasons' short names in the piece's language: "Pedal held at the end".
    var names: [String]
    /// What each reason means, in the piece's language.
    var texts: [String]
    var span: Range<Double>?
    var id: Int { bar }
}

/// The bars Check asks about, as music-core answers `check` and `check.resolve`: the flags in bar order, how many are open,
/// where the doubts come from, and a scan's pages as the server's page reports kept with it tell them (v0.4).
struct CheckShelf: Equatable, Sendable {
    /// A bar with its flags, as the drawer lists it.
    struct BarFlags: Identifiable, Equatable, Sendable {
        var bar: Int
        var flags: [CheckFlagEntry]
        var id: Int { bar }
        var span: Range<Double>? { flags.lazy.compactMap(\.span).first }
        /// The bar shows its crop and the engines' readings when selected (`CheckShelf.reviewed`).
        var reviewed: Bool { flags.contains { CheckShelf.reviewed.contains($0.reason) } }
    }

    /// A piece of the pieces layer with its flagged bars, open and in all (version 0.5, `check` "pieces"): Check by piece.
    struct PieceEntry: Identifiable, Equatable, Sendable {
        var title: String
        var firstBar: Int
        var lastBar: Int
        var open: Int
        var total: Int
        var id: Int { firstBar }

        func holds(_ bar: Int) -> Bool { bar >= firstBar && bar <= lastBar }
    }

    /// A bar whose notes may be read wrong, by its number.
    struct DoubtfulBar: Equatable, Sendable {
        var bar: Int
        var span: Range<Double>
    }

    var flags: [CheckFlagEntry] = []
    /// The pieces of the layer, in score order; empty without a pieces layer.
    var pieces: [PieceEntry] = []
    /// A recording's bars with notes of uncertain length, in bar order (#352).
    var lengths: [UncertainLengthsEntry] = []
    var open = 0
    /// "scanned", "transcribed" or "imported".
    var origin = "imported"
    var engine: String?
    /// The scan's pages, in order; empty without page reports.
    var pages: [CheckPageEntry] = []
    /// Where each page of a scan's notes starts, in order, with or without reports; empty for other notes (v1.5 i-7).
    var pageStarts: [CheckPageStart] = []
    /// The PDF's pages no engine read and those the notes have, kept with the notes (project file 18); empty when none.
    var unreadPages: [Int] = []
    var readPages: [Int] = []
    /// The working notes' music by its SHA-256 (v1.3 i-2), as `scan.join` named the score: what this iPad keeps of a scan's
    /// bars to check is found by it (`ScanReviewStore`).
    var fingerprint: String?
    /// The bars of notes read from a PDF or photos that may be read wrong, in order: those with an open flag about their notes
    /// and those the reader of a PDF was unsure of.
    var doubtful: [DoubtfulBar] = []
    /// The player's marks «что не так» on notes read from a PDF or photos (v1.6 c-14b3), in bar order; empty for others.
    var marks: [ReadingMarkEntry] = []

    init() {}

    init?(answer: String) {
        guard let object = facadeObject(answer), object["error"] == nil else { return nil }
        func number(_ value: Any?) -> Double? { (value as? NSNumber)?.doubleValue }
        func spanOf(_ value: Any?) -> Range<Double>? {
            (value as? [String: Any]).flatMap { span in
                number(span["onset"]).flatMap { onset in number(span["end"]).map { onset..<max($0, onset + 1) } }
            }
        }
        lengths = (object["lengths"] as? [[String: Any]] ?? []).compactMap { entry in
            guard let bar = number(entry["bar"]) else { return nil }
            return UncertainLengthsEntry(
                bar: Int(bar), noteIds: entry["noteIds"] as? [String] ?? [], names: entry["names"] as? [String] ?? [],
                texts: entry["texts"] as? [String] ?? [], span: spanOf(entry["span"])
            )
        }
        flags = (object["flags"] as? [[String: Any]] ?? []).compactMap { entry in
            guard let bar = number(entry["bar"]) else { return nil }
            let span = spanOf(entry["span"])
            return CheckFlagEntry(
                bar: Int(bar), reason: entry["reason"] as? String ?? "", name: entry["name"] as? String ?? "",
                text: entry["text"] as? String ?? "", resolved: entry["resolved"] as? Bool ?? false, span: span
            )
        }
        pieces = (object["pieces"] as? [[String: Any]] ?? []).compactMap { entry in
            guard let first = number(entry["firstBar"]), let last = number(entry["lastBar"]) else { return nil }
            return PieceEntry(
                title: entry["title"] as? String ?? "", firstBar: Int(first), lastBar: Int(last),
                open: Int(number(entry["open"]) ?? 0), total: Int(number(entry["total"]) ?? 0)
            )
        }
        open = Int(number(object["open"]) ?? 0)
        origin = object["origin"] as? String ?? "imported"
        engine = object["engine"] as? String
        fingerprint = object["fingerprint"] as? String
        pages = (object["pages"] as? [[String: Any]] ?? []).compactMap { entry in
            guard let page = number(entry["page"]) else { return nil }
            return CheckPageEntry(
                page: Int(page), quality: entry["quality"] as? String ?? "good", rotation: Int(number(entry["rotation"]) ?? 0),
                bars: Int(number(entry["bars"]) ?? 0), doubtful: Int(number(entry["doubtful"]) ?? 0),
                firstBar: number(entry["firstBar"]).map { Int($0) }, lastBar: number(entry["lastBar"]).map { Int($0) }
            )
        }
        pageStarts = CheckPageStart.all(object["pageStarts"])
        unreadPages = (object["unreadPages"] as? [NSNumber] ?? []).map(\.intValue)
        readPages = (object["readPages"] as? [NSNumber] ?? []).map(\.intValue)
        doubtful = (object["doubtful"] as? [[String: Any]] ?? []).compactMap { entry in
            guard let bar = number(entry["bar"]), let span = spanOf(entry["span"]) else { return nil }
            return DoubtfulBar(bar: Int(bar), span: span)
        }
        marks = ReadingMarkEntry.all(object["marks"])
    }

    var hasFlags: Bool { !flags.isEmpty }

    /// Something to check: a flag, a recording's notes of uncertain length (#352), which a recording heard without a
    /// flag can have too, or a mark «что не так» (v1.6 c-14b3); More offers Check for any (E-sheets-1).
    var hasEntries: Bool { hasFlags || !lengths.isEmpty || !marks.isEmpty }

    /// Notes read from a PDF or photos take marks «что не так»; music-core refuses them on others (`check.mark`).
    var takesMarks: Bool { origin == "scanned" }

    /// The reason of a scan's bar no two engines agree on some staff of (v1.3), as `check` writes music-core's CheckReason.
    static let enginesDisagree = "enginesDisagree"
    /// The reason of a scan's bar read again by another engine (v1.6 c-14b3: one the player marked as read badly).
    static let readAgain = "readAgain"
    /// The reasons whose bar shows its crop and the engines' readings (`ScanReviewBlock`), so the player can take another
    /// reading, the earlier one included (`corrections.variant`).
    static let reviewed: Set<String> = [enginesDisagree, readAgain]

    /// The bars still to check, each with its open flags, in bar order.
    var openBars: [BarFlags] { group(flags.filter { !$0.resolved }) }

    /// The bars still to check in one piece of the layer, or in every piece without one.
    func openBars(in piece: PieceEntry?) -> [BarFlags] {
        guard let piece else { return openBars }
        return openBars.filter { piece.holds($0.bar) }
    }

    /// The bars checked, every flag on them, in bar order.
    var resolvedBars: [BarFlags] { group(flags.filter(\.resolved)) }

    private func group(_ flags: [CheckFlagEntry]) -> [BarFlags] {
        var bars: [BarFlags] = []
        for flag in flags {
            if bars.last?.bar == flag.bar { bars[bars.count - 1].flags.append(flag) } else { bars.append(BarFlags(bar: flag.bar, flags: [flag])) }
        }
        return bars
    }

    /// The flag's explanations, each reason once.
    static func explanations(_ flags: [CheckFlagEntry]) -> [String] {
        var seen: [String] = []
        for flag in flags where !seen.contains(flag.text) { seen.append(flag.text) }
        return seen
    }
}

/// A bar's notes to correct (S1-I7), as music-core answers `corrections`: each note as it sounds, the imported notes taken
/// out anywhere, and how many corrections the piece's edit log holds.
struct NoteCorrections: Equatable, Sendable {
    /// Where a note starts: its bar and beat, and the rest of the beat in words when off the beat.
    struct Place: Equatable, Sendable {
        var bar: Int
        var beat: Int
        var offset: String?

    }

    struct Entry: Identifiable, Equatable, Sendable {
        var id: String
        var pitch: Int
        /// "E5".
        var name: String
        var place: Place
        /// "an eighth", in the piece's language.
        var length: String
        var velocity: Int
        var edited: Bool
        /// From another version (0022): restored there, not corrected here.
        var taken: Bool
        var canEarlier: Bool
        var canShorter: Bool
    }

    struct Removed: Identifiable, Equatable, Sendable {
        var id: String
        var name: String
        var place: Place
    }

    var bar: Int
    var notes: [Entry]
    var removed: [Removed]
    var count: Int

    /// The bar of any corrections answer (`CorrectionsAnswer`, `PieceCore.corrections`).
    init(_ answer: CorrectionsAnswer) {
        bar = answer.bar
        notes = answer.notes.map {
            Entry(
                id: $0.id, pitch: $0.pitch, name: $0.name, place: Place(bar: $0.atBar, beat: $0.beat, offset: $0.offset), length: $0.length,
                velocity: $0.velocity, edited: $0.edited, taken: $0.taken, canEarlier: $0.canEarlier, canShorter: $0.canShorter
            )
        }
        removed = answer.removed.map { Removed(id: $0.id, name: $0.name, place: Place(bar: $0.atBar, beat: $0.beat, offset: $0.offset)) }
        count = answer.edits.count
    }
}
