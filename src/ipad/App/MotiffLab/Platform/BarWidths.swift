import Foundation

/// How wide the bars of a piece's notes stand when nothing presses them, and how much closer each can come before its notes
/// touch: read once from the piece laid out on one long line, it tells the width of any lines the bars are parted into, so
/// a number of bars in a line is found too many without laying it out. In the page's units (`PieceSheet`).
struct BarWidths: Sendable {
    struct Bar: Sendable {
        let width: Double
        /// The least part of its width that keeps its notes apart.
        let closest: Double
    }

    /// The lines a piece is parted into: how wide the one in the middle stands by itself, and the least width that keeps
    /// the notes of every one apart.
    struct Lines: Equatable, Sendable {
        let natural: Double
        let least: Double
    }

    let bars: [Bar]
    /// What a line has before its first note that a bar inside a line does not: the clefs, the key and the meter.
    let opening: Double

    init(page: String) {
        var bars: [Bar] = [], leads: [Double] = []
        for staves in Dictionary(grouping: EngravedStaff.all(in: page), by: \.bar).sorted(by: { $0.key < $1.key }).map(\.value) {
            guard let top = staves.first else { continue }
            let first = staves.flatMap(\.signs).filter { $0.head != nil }.map(\.left).min()
            leads.append((first ?? top.left) - top.left)
            bars.append(Bar(width: (top.right - top.left) / Self.units, closest: staves.map(Self.closest).max() ?? 0))
        }
        self.bars = bars
        let inside = leads.dropFirst().sorted()
        opening = max(0, ((leads.first ?? 0) - (inside.isEmpty ? 0 : inside[inside.count / 2])) / Self.units)
    }

    /// The bars parted into lines that begin with the bars `starts` (from 0): each line without the page's sides.
    func lines(from starts: [Int]) -> Lines {
        let ends = starts.dropFirst() + [bars.count]
        let all: [(natural: Double, least: Double)] = zip(starts, ends).compactMap { start, end in
            guard start >= 0, start < end, end <= bars.count else { return nil }
            let line = bars[start..<end]
            // The first bar of all has the opening in its own width.
            let width = line.reduce(0) { $0 + $1.width } + (start == 0 ? 0 : opening)
            return (width, (width - opening) * (line.map(\.closest).max() ?? 0) + opening)
        }
        let natural = all.map(\.natural).sorted()
        return Lines(natural: natural.isEmpty ? 0 : natural[natural.count / 2], least: all.map(\.least).max() ?? 0)
    }

    /// The page's SVG is in tenths of the page's units.
    private static let units = 10.0

    /// The least part of its width a staff can take: over each two signs that stand close enough to touch, the room they
    /// need over the room they have.
    private static func closest(_ staff: EngravedStaff) -> Double {
        let heads = staff.signs.filter { $0.head != nil }.sorted { $0.left < $1.left }
        var closest = 0.0
        for sign in staff.signs {
            // An accidental moves with its own note, the nearest after it on its height.
            guard let note = sign.head != nil ? sign : heads.first(where: { Room.own.contains($0.left - sign.left) && abs($0.y - sign.y) < Room.sameHeight })
            else { continue }
            let clear = sign.head != nil ? Room.betweenHeads : Room.beforeAccidental
            let near = sign.head != nil ? Room.headsNear : Room.accidentalNear
            for head in heads {
                let apart = note.left - head.left
                guard Room.columns.contains(apart), abs(head.y - sign.y) < near, let width = head.head else { continue }
                let signs = width + note.left - sign.left
                // What stands over the note before already is of another voice: it is not what presses them.
                guard signs <= apart + Room.over else { continue }
                closest = max(closest, (signs + clear) / apart)
            }
        }
        return closest
    }

    /// The distances the signs are compared by, in tenths of the page's units, where a staff is 720 high.
    private enum Room {
        /// How far apart two notes one after another stand: closer they are one chord, further they never touch.
        static let columns = 240.0...1200.0
        /// How far before its note an accidental stands, and how much their heights may differ.
        static let own = 0.0..<900.0
        static let sameHeight = 20.0
        /// How near in height two heads, or a head and an accidental, are to touch: a head is a space of the staff high.
        static let headsNear = 170.0
        static let accidentalNear = 300.0
        /// What stays between two heads; an accidental may come under the round of the head before it.
        static let betweenHeads = 20.0
        static let beforeAccidental = -40.0
        static let over = 60.0
    }
}

extension BarWidths {
    /// The widths of the bars of music-core's `notation`, as even as `evenness` says, whatever lines it stands on; those of
    /// the last few asked for are kept, so choosing another number of bars in a line measures nothing again. Nil when
    /// Verovio cannot lay it out. Call it through `MusicCore.run`.
    static func of(_ notation: Engraver.Notation, evenness: Double) -> BarWidths? {
        let mei = ["<sb />", "<pb />"].reduce(notation.mei) { $0.replacingOccurrences(of: $1, with: "") }
        if let kept = Kept.shared.widths(of: mei, evenness: evenness) { return kept }
        let options = Engraver.a4(evenness: evenness, changed: [
            "breaks": "none", "adjustPageWidth": true, "adjustPageHeight": true, "justifyVertically": false, "header": "none",
        ])
        guard let widths = Engraver.strip(of: mei, options: options).map(BarWidths.init(page:)), !widths.bars.isEmpty else { return nil }
        Kept.shared.keep(widths, of: mei, evenness: evenness)
        return widths
    }

    /// The widths measured last, by the notes and their evenness: of the piece open, even and dense, in two keys.
    private final class Kept: @unchecked Sendable {
        static let shared = Kept()
        private static let most = 4
        private let lock = NSLock()
        private var all: [(mei: String, evenness: Double, widths: BarWidths)] = []

        func widths(of mei: String, evenness: Double) -> BarWidths? {
            lock.withLock { all.first { $0.evenness == evenness && $0.mei == mei }?.widths }
        }

        func keep(_ widths: BarWidths, of mei: String, evenness: Double) {
            lock.withLock { all = Array(([(mei, evenness, widths)] + all).prefix(Self.most)) }
        }
    }
}
