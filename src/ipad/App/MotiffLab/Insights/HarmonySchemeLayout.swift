import CoreGraphics
import Foundation
import UIKit

/// The harmony scheme laid out (v1.19 plan item 4, lane scheme item 3; the proposal's mockups and their layout,
/// product/research/piece-map-2026-12-08/tools/shots.cjs): the three zones as columns, home at the left and tension at the
/// right; a node per chord, its size by the bars it holds; the two main nodes on one line, the others in rows that keep the
/// strongest steps straight and short; an arrow per step, curved apart where the music goes both ways, its width by how
/// often it is heard, the rare ones pale. A descent: a bead per chord struck, its height by the lowest note, home at the
/// start and tension at the end. A pure function of the stretch and the room (HarmonySchemeLayoutTests: no overlap, inside
/// the frame); drawing it is `HarmonySchemeView`'s. Where music-core's chords stand is decided here, nothing musical.
enum HarmonySchemeLayout {
    /// The lengths the layout keeps, the kit's (`kit`).
    struct Metrics: Equatable {
        /// A fingertip: the least target round a node, a bead or an arrow.
        var touch: CGFloat
        /// The room over the columns for the zones' names.
        var header: CGFloat
        var margin: CGFloat
        var gap: CGFloat
        /// A bead's radius at most.
        var bead: CGFloat
        /// A character of a bead's name, about: the caption's size as the reader's text size makes it, times the share of
        /// its size a character of the UI face is wide on average.
        var glyph: CGFloat

        static var kit: Metrics {
            let caption = UIFontMetrics(forTextStyle: .body).scaledValue(for: DSType.caption.token.size)
            return Metrics(touch: CGFloat.ds("h-touch"), header: CGFloat.ds("s-8"), margin: CGFloat.ds("s-4"), gap: CGFloat.ds("s-2"),
                           bead: CGFloat.ds("s-2"), glyph: 0.6 * caption)
        }
    }

    struct Zone: Equatable {
        var zone: String
        var minX: CGFloat
        var maxX: CGFloat
        var midX: CGFloat { (minX + maxX) / 2 }
        var width: CGFloat { maxX - minX }
    }

    struct Node: Equatable {
        var id: String
        var center: CGPoint
        var radius: CGFloat
    }

    /// A step drawn: a quadratic curve from the edge of one node to the edge of the other.
    struct Arrow: Equatable {
        /// Its index in the stretch's `steps`.
        var step: Int
        var start: CGPoint
        var control: CGPoint
        var end: CGPoint
        var width: CGFloat
        var pale: Bool
        /// Where «5 раз» stands, beside the curve's middle, on the strongest; nil for none.
        var label: CGPoint?

        func point(_ t: CGFloat) -> CGPoint {
            let u = 1 - t
            return CGPoint(x: u * u * start.x + 2 * u * t * control.x + t * t * end.x,
                           y: u * u * start.y + 2 * u * t * control.y + t * t * end.y)
        }
    }

    struct Bead: Equatable {
        /// Its index in the stretch's `descent`.
        var entry: Int
        var center: CGPoint
        var radius: CGFloat
        /// Its chord's symbol is written over it (named, and not crowding the name before).
        var named: Bool
    }

    struct Drawn: Equatable {
        var size: CGSize
        var zones: [Zone]
        var nodes: [Node]
        var arrows: [Arrow]
        var beads: [Bead]
        /// A descent's path: home, each bead, tension.
        var line: [CGPoint]

        func node(_ id: String?) -> Node? { nodes.first { $0.id == id } }
    }

    /// What a touch on the scheme lands on.
    enum Hit: Equatable {
        case node(String)
        case step(Int)
        case bead(Int)
    }

    /// The columns' shares of the width: home, aside, tension (the mockups: the aside column holds the most).
    static let shares: [CGFloat] = [0.27, 0.46, 0.27]

    static func layout(_ stretch: HarmonyMap.Stretch, in size: CGSize, metrics: Metrics = .kit) -> Drawn {
        var left: CGFloat = 0
        let zones = zip(HarmonyScheme.zones, shares).map { zone, share -> Zone in
            defer { left += share * size.width }
            return Zone(zone: zone, minX: left, maxX: left + share * size.width)
        }
        let body = CGRect(x: 0, y: metrics.header, width: size.width, height: max(0, size.height - metrics.header - metrics.margin))
        var drawn = Drawn(size: size, zones: zones, nodes: [], arrows: [], beads: [], line: [])
        guard size.width > 0, body.height > 0, !stretch.unclear else { return drawn }
        let sizes = Sizes(stretch, zones: zones, body: body, metrics: metrics)
        if stretch.isDescent {
            descent(stretch, into: &drawn, sizes: sizes, body: body, metrics: metrics)
        } else {
            drawn.nodes = fitted(web(stretch, zones: zones, body: body, sizes: sizes, metrics: metrics), in: body, metrics: metrics)
        }
        // The arrows may use the margin under the body, never the zones' names over it.
        let room = CGRect(x: 0, y: metrics.header, width: size.width, height: max(0, size.height - metrics.header))
        drawn.arrows = arrows(stretch, drawn: drawn, room: room, metrics: metrics, homeOnly: stretch.isDescent)
        return drawn
    }

    /// The layout of the stretch last drawn, kept while it is drawn again in the same room with the same lengths: the map
    /// is drawn again about 30 times a second while it plays (the player's tick), and then only what is lit changes
    /// (`HarmonySchemeView`). A stretch compares as a whole (its id and its chords, steps and beads), so a map read again,
    /// in another language, is laid out again.
    final class Cache {
        private struct Key: Equatable {
            var stretch: HarmonyMap.Stretch
            var size: CGSize
            var metrics: Metrics
        }

        private var key: Key?
        private var kept: Drawn?
        /// How many layouts it has worked out (HarmonySchemeLayoutTests).
        private(set) var made = 0

        func layout(_ stretch: HarmonyMap.Stretch, in size: CGSize, metrics: Metrics) -> Drawn {
            let key = Key(stretch: stretch, size: size, metrics: metrics)
            if key == self.key, let kept { return kept }
            let drawn = HarmonySchemeLayout.layout(stretch, in: size, metrics: metrics)
            self.key = key
            kept = drawn
            made += 1
            return drawn
        }
    }

    /// What a touch lands on: a node, else a bead, else the nearest arrow within a fingertip; nil on empty paper
    /// (E-scheme-3: a miss acts on nothing).
    static func hit(_ point: CGPoint, in drawn: Drawn, metrics: Metrics = .kit) -> Hit? {
        let reach = metrics.touch / 2
        func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }
        if let node = drawn.nodes.filter({ distance($0.center, point) <= max($0.radius, reach) })
            .min(by: { distance($0.center, point) < distance($1.center, point) }) {
            return .node(node.id)
        }
        if let bead = drawn.beads.filter({ distance($0.center, point) <= reach })
            .min(by: { distance($0.center, point) < distance($1.center, point) }) {
            return .bead(bead.entry)
        }
        let near = drawn.arrows.map { arrow in
            (arrow.step, stride(from: 0, through: 1, by: 0.05).map { distance(arrow.point(CGFloat($0)), point) }.min() ?? .infinity)
        }
        return near.filter { $0.1 <= reach }.min { $0.1 < $1.1 }.map { .step($0.0) }
    }

    // MARK: - Sizes

    /// The nodes' radii: a disc's area by the bars its chord holds, the heaviest the most the room allows, none under a
    /// fingertip where the room has one (the mockups: Bach's F of one bar half as wide as C of five).
    struct Sizes {
        var most: CGFloat
        var least: CGFloat
        var heaviest: Int

        init(_ stretch: HarmonyMap.Stretch, zones: [Zone], body: CGRect, metrics: Metrics) {
            most = max(1, min(zones[0].width * 0.3, body.height * 0.15))
            least = min(most, metrics.touch / 2)
            heaviest = max(1, stretch.chords.map(\.bars).max() ?? 1)
        }

        func radius(_ chord: HarmonyMap.Chord) -> CGFloat {
            max(least, most * CGFloat((Double(max(0, chord.bars)) / Double(heaviest)).squareRoot()))
        }
    }

    // MARK: - The web

    /// The zone a chord stands in; a zone music-core may name later stands aside.
    private static func zone(_ chord: HarmonyMap.Chord) -> String {
        HarmonyScheme.zones.contains(chord.zone) ? chord.zone : "aside"
    }

    /// How often the music goes from one chord to another.
    private static func count(_ a: String?, _ b: String?, _ stretch: HarmonyMap.Stretch) -> Int {
        stretch.steps.filter { $0.from == a && $0.to == b }.reduce(0) { $0 + $1.count }
    }

    /// How often the music goes between two chords, both ways.
    private static func between(_ a: String?, _ b: String?, _ stretch: HarmonyMap.Stretch) -> Int {
        count(a, b, stretch) + count(b, a, stretch)
    }

    private static func strength(_ id: String, _ stretch: HarmonyMap.Stretch) -> Int {
        stretch.steps.filter { $0.from == id || $0.to == id }.reduce(0) { $0 + $1.count }
    }

    /// The chords of a zone, the heaviest first (then the most heard with `toward`, then the most heard, then in music-core's
    /// order).
    private static func ranked(_ zone: String, _ stretch: HarmonyMap.Stretch, toward: String? = nil) -> [HarmonyMap.Chord] {
        let order = stretch.chords.map(\.id)
        func before(_ a: HarmonyMap.Chord, _ b: HarmonyMap.Chord) -> Bool {
            if a.bars != b.bars { return a.bars > b.bars }
            let towardA = between(a.id, toward, stretch), towardB = between(b.id, toward, stretch)
            if towardA != towardB { return towardA > towardB }
            let heardA = strength(a.id, stretch), heardB = strength(b.id, stretch)
            if heardA != heardB { return heardA > heardB }
            return (order.firstIndex(of: a.id) ?? 0) < (order.firstIndex(of: b.id) ?? 0)
        }
        return stretch.chords.filter { Self.zone($0) == zone }.sorted(by: before)
    }

    /// The nodes in their columns: the main home and tension nodes on the middle line (of tension chords as heavy, the one
    /// heard most with home: Für Elise's C, E before G♯dim7), the other home and tension nodes
    /// above and below them; aside, the chord that carries the music from home to tension on the middle line where it
    /// does so more often than the music goes from home to tension straight, the rest in rows above and below, the most
    /// heard nearest the middle, the one that leans towards tension (a pull, more steps to it) at the right of its row.
    private static func web(_ stretch: HarmonyMap.Stretch, zones: [Zone], body: CGRect, sizes: Sizes, metrics: Metrics) -> [Node] {
        let home = ranked("home", stretch), tension = ranked("tension", stretch, toward: home.first?.id)
        var aside = ranked("aside", stretch).sorted { strength($0.id, stretch) > strength($1.id, stretch) }
        let bridge = { (chord: HarmonyMap.Chord) in
            min(count(home.first?.id, chord.id, stretch), count(chord.id, tension.first?.id, stretch))
        }
        var middle: HarmonyMap.Chord?
        if home.isEmpty || tension.isEmpty {
            middle = aside.first // no line across: the most heard aside chord stands on it
        } else if let best = aside.max(by: { bridge($0) < bridge($1) }), bridge(best) > count(home.first?.id, tension.first?.id, stretch) {
            middle = best
        }
        aside.removeAll { $0.id == middle?.id }
        let half = body.height / 2
        // As many rows each side as the heaviest node leaves room for: one above and one below, as the mockups draw them.
        let fitRows = max(1, Int((half - sizes.most) / (2 * sizes.most + metrics.gap)))
        let perRow = aside.count <= 2 ? 1 : max(2, Int((Double(aside.count) / Double(2 * fitRows)).rounded(.up)))
        aside = together(aside, stretch, perRow: perRow)
        let rows = stride(from: 0, to: aside.count, by: perRow).map { Array(aside[$0..<min(aside.count, $0 + perRow)]) }
        // Slot 0 is the middle line, then one above, one below, two above…: the levels each side needs.
        let levels = { (slots: Int) in (slots + 1) / 2 }
        let sides = max(levels(rows.count), levels(max(home.count, tension.count) - 1))
        // A lane is left outside the rows for the arrows that go round them (the way home under F in Bach), where the rows
        // keep the room for their nodes besides.
        let lane = 2 * metrics.gap + metrics.touch / 2, levelsEachSide = CGFloat(sides)
        let rowStep = sides == 0 ? 0 : min(max((half - sizes.most - lane) / levelsEachSide,
                                               min((half - sizes.most) / levelsEachSide, 1.6 * sizes.least + metrics.gap)),
                                           2.2 * sizes.most + metrics.gap)
        func y(_ slot: Int) -> CGFloat { body.midY + CGFloat(slot.isMultiple(of: 2) ? slot / 2 : -(slot + 1) / 2) * rowStep }
        var nodes: [Node] = []
        for (column, chords) in [(zones[0], home), (zones[2], tension)] {
            for (index, chord) in chords.enumerated() {
                nodes.append(Node(id: chord.id, center: CGPoint(x: column.midX, y: y(index)), radius: sizes.radius(chord)))
            }
        }
        if let middle {
            nodes.append(Node(id: middle.id, center: CGPoint(x: zones[1].midX, y: body.midY), radius: sizes.radius(middle)))
        }
        let lean = { (chord: HarmonyMap.Chord) in
            (chord.pull == nil ? 0 : 1000) + between(chord.id, tension.first?.id, stretch) - between(chord.id, home.first?.id, stretch)
        }
        for (index, row) in rows.enumerated() { // the middle line is the bridge's: the rows from slot 1, above first
            for (place, chord) in together(row.sorted(by: { lean($0) < lean($1) }), stretch).enumerated() {
                let x = zones[1].minX + zones[1].width * CGFloat(place + 1) / CGFloat(row.count + 1)
                nodes.append(Node(id: chord.id, center: CGPoint(x: x, y: y(index + 1)), radius: sizes.radius(chord)))
            }
        }
        return nodes
    }

    /// Chords with the two the music goes between most (twice or more) side by side, in one row of `perRow` where the list
    /// is cut into rows: so their arrow stays short and passes no other node (Für Elise's C: A7 → Dm beside each other).
    private static func together(_ row: [HarmonyMap.Chord], _ stretch: HarmonyMap.Stretch, perRow: Int = .max) -> [HarmonyMap.Chord] {
        // The pair heard together most, the first such in the list's order.
        var strongest: (a: Int, b: Int)?
        var most = 1
        for a in row.indices {
            for b in row.indices where b > a {
                let count = between(row[a].id, row[b].id, stretch)
                if count > most {
                    most = count
                    strongest = (a, b)
                }
            }
        }
        guard perRow > 1, let pair = strongest, pair.b - pair.a > 1 || pair.a / perRow != pair.b / perRow else {
            return row
        }
        var row = row
        let second = row.remove(at: pair.b)
        let first = row.remove(at: pair.a)
        // The first the last of its row: the pair takes the row's last two places.
        let start = pair.a % perRow == perRow - 1 ? pair.a - 1 : pair.a
        row.insert(contentsOf: [first, second], at: start)
        return row
    }

    /// The radii made smaller, all by one share, where two nodes would touch, and each kept inside the body under the zones'
    /// names: the layout stays calm on a crowded stretch rather than overlapping (plan risk «тесно», E-scheme-10).
    static func fitted(_ nodes: [Node], in body: CGRect, metrics: Metrics) -> [Node] {
        var share: CGFloat = 1
        for (index, a) in nodes.enumerated() {
            for b in nodes[(index + 1)...] {
                let apart = hypot(a.center.x - b.center.x, a.center.y - b.center.y) - metrics.gap
                if a.radius + b.radius > 0 { share = min(share, max(0, apart) / (a.radius + b.radius)) }
            }
        }
        return nodes.map { node in
            var node = node
            let room = min(node.center.x - body.minX, body.maxX - node.center.x, node.center.y - body.minY, body.maxY - node.center.y)
            node.radius = max(1, min(node.radius * share, room - 1))
            return node
        }
    }

    // MARK: - The descent

    /// The beads between home and tension: the chords struck one after the other, from the home chord to where the descent
    /// arrives at tension. The home node stands for the first home chord struck where at most two chords come before it (an
    /// upbeat, Chopin's second half opening on B7), the tension node for the last tension chord struck where at most two
    /// come after it (the arrival home, which the arrow home draws); the line runs from the one to the other. A bead's
    /// height by its lowest note, named where music-core is sure and the name before it leaves room.
    private static func descent(_ stretch: HarmonyMap.Stretch, into drawn: inout Drawn, sizes: Sizes, body: CGRect, metrics: Metrics) {
        let beads = stretch.beads
        let home = ranked("home", stretch).first
        let arrival = beads.last { stretch.chord($0.chord)?.zone == "tension" }?.chord
        let tension = stretch.chord(arrival) ?? ranked("tension", stretch).first
        var kept = beads.indices
        var homeLow: Int?, tensionLow: Int?
        if let start = beads.firstIndex(where: { $0.chord != nil && $0.chord == home?.id }), start <= 2 {
            kept = (beads[start...].firstIndex { $0.chord != home?.id } ?? beads.endIndex)..<kept.upperBound
            homeLow = beads[start].low
        }
        if let end = beads[kept].lastIndex(where: { $0.chord != nil && $0.chord == tension?.id }), beads.count - 1 - end <= 2 {
            kept = kept.lowerBound..<((beads[kept.lowerBound..<end].lastIndex { $0.chord != tension?.id }).map { $0 + 1 } ?? kept.lowerBound)
            tensionLow = beads[end].low
        }
        let lows = beads[kept].map(\.low) + [homeLow, tensionLow].compactMap { $0 }
        let highest = lows.max() ?? 60, lowest = lows.min() ?? 60
        let top = body.minY + 2 * metrics.gap, bottom = body.maxY - metrics.gap
        func y(_ low: Int) -> CGFloat {
            highest == lowest ? body.midY : top + CGFloat(highest - low) / CGFloat(highest - lowest) * (bottom - top)
        }
        let aside = drawn.zones[1]
        let pad = 2 * metrics.gap
        let count = kept.count
        let spacing = count > 1 ? (aside.width - 2 * pad) / CGFloat(count - 1) : 0
        let radius = count > 1 ? max(2, min(metrics.bead, spacing / 2 - 1)) : metrics.bead
        var lastNamed: (x: CGFloat, room: CGFloat)?
        drawn.beads = kept.enumerated().map { place, entry in
            let x = count > 1 ? aside.minX + pad + spacing * CGFloat(place) : aside.midX
            let symbol = beads[entry].unsure ? nil : beads[entry].symbol
            var named = false
            if let symbol {
                let room = CGFloat(symbol.count) * metrics.glyph + metrics.gap
                named = lastNamed.map { x - $0.x >= ($0.room + room) / 2 } ?? true
                if named { lastNamed = (x, room) }
            }
            return Bead(entry: entry, center: CGPoint(x: x, y: y(beads[entry].low)), radius: radius, named: named)
        }
        var nodes: [Node] = []
        for (chord, zone, low) in [(home, drawn.zones[0], homeLow), (tension, drawn.zones[2], tensionLow)] {
            guard let chord else { continue }
            let r = sizes.radius(chord)
            let at = min(max(low.map(y) ?? (y(highest) + y(lowest)) / 2, body.minY + r), body.maxY - r)
            nodes.append(Node(id: chord.id, center: CGPoint(x: zone.midX, y: at), radius: r))
        }
        drawn.nodes = fitted(nodes, in: body, metrics: metrics)
        let from = homeLow == nil ? nil : drawn.node(home?.id)?.center, to = tensionLow == nil ? nil : drawn.node(tension?.id)?.center
        drawn.line = [from].compactMap { $0 } + drawn.beads.map(\.center) + [to].compactMap { $0 }
    }

    // MARK: - Arrows

    /// An arrow per step between two nodes drawn; in a descent only the way home, which the steps must hold (E-scheme-7).
    private static func arrows(_ stretch: HarmonyMap.Stretch, drawn: Drawn, room: CGRect, metrics: Metrics, homeOnly: Bool) -> [Arrow] {
        let most = max(1, stretch.steps.map(\.count).max() ?? 1)
        // What an arrow keeps clear of: the nodes and a descent's beads.
        let obstacles = drawn.nodes + drawn.beads.map { Node(id: "", center: $0.center, radius: $0.radius) }
        // A descent's way home bends away from its beads, under them as the mockup draws it.
        let beadsMiddle = drawn.beads.isEmpty ? nil : CGPoint(x: drawn.beads.map(\.center.x).reduce(0, +) / CGFloat(drawn.beads.count),
                                                              y: drawn.beads.map(\.center.y).reduce(0, +) / CGFloat(drawn.beads.count))
        let labelled = Set(stretch.steps.indices.filter { stretch.steps[$0].count >= 2 && 2 * stretch.steps[$0].count >= most }
            .sorted { stretch.steps[$0].count > stretch.steps[$1].count }.prefix(4))
        return stretch.steps.enumerated().compactMap { index, step in
            guard step.from != step.to, let a = drawn.node(step.from), let b = drawn.node(step.to) else { return nil }
            if homeOnly && !(stretch.chord(step.from)?.zone == "tension" && stretch.chord(step.to)?.zone == "home") { return nil }
            let both = stretch.steps.contains { $0.from == step.to && $0.to == step.from }
            var arrow = curve(a, b, both: both, away: homeOnly ? beadsMiddle : nil, obstacles: obstacles, room: room, metrics: metrics)
            arrow.step = index
            arrow.width = min(5, 1 + 0.8 * CGFloat(step.count))
            arrow.pale = 3 * step.count < most || step.count < 2
            if labelled.contains(index) { arrow.label = label(arrow, clearOf: drawn.nodes, metrics: metrics) }
            return arrow
        }
    }

    /// Where «5 раз» stands: beside the curve's middle, across it, on its outer side, else its inner side (a straight arrow:
    /// above it first), wherever the words clear every node; nil where neither does (two nodes side by side: the card says
    /// how often).
    private static func label(_ arrow: Arrow, clearOf nodes: [Node], metrics: Metrics) -> CGPoint? {
        let mid = arrow.point(0.5), base = CGPoint(x: (arrow.start.x + arrow.end.x) / 2, y: (arrow.start.y + arrow.end.y) / 2)
        let dx = arrow.end.x - arrow.start.x, dy = arrow.end.y - arrow.start.y, length = max(1, hypot(dx, dy))
        // The normal across the arrow that points up the screen; the bend's side of it where the curve bends.
        let up = dx >= 0 ? CGPoint(x: dy / length, y: -dx / length) : CGPoint(x: -dy / length, y: dx / length)
        let bend = (mid.x - base.x) * up.x + (mid.y - base.y) * up.y
        let out = bend >= -1 ? up : CGPoint(x: -up.x, y: -up.y)
        let away = arrow.width / 2 + 1.5 * metrics.gap
        // The words as a box half a fingertip wide and a gap high each way, half a gap clear of a node.
        func clear(_ point: CGPoint, _ node: Node) -> Bool {
            hypot(max(abs(point.x - node.center.x) - metrics.touch / 2, 0), max(abs(point.y - node.center.y) - metrics.gap, 0))
                >= node.radius + metrics.gap / 2
        }
        let sides: [CGFloat] = [1, -1]
        for side in sides {
            let point = CGPoint(x: mid.x + side * out.x * away, y: mid.y + side * out.y * away)
            if nodes.allSatisfy({ clear(point, $0) }) { return point }
        }
        return nil
    }

    /// The curve from `a` to `b`: bent to one side where the music also goes back (each way on its own side), else straight
    /// where it passes no other node or bead, else bent the least way that clears them, clockwise first (the way out over
    /// the top, the way home underneath, as the mockups draw it); always inside the room where a way inside is clear. With
    /// `away` (a descent's way home), bent well away from that point first.
    private static func curve(_ a: Node, _ b: Node, both: Bool, away: CGPoint?, obstacles: [Node], room: CGRect, metrics: Metrics) -> Arrow {
        let dx = b.center.x - a.center.x, dy = b.center.y - a.center.y
        let length = max(1, hypot(dx, dy))
        let normal = CGPoint(x: -dy / length, y: dx / length)
        let mid = CGPoint(x: (a.center.x + b.center.x) / 2, y: (a.center.y + b.center.y) / 2)
        // Both ways: each bent to its own right of the way it goes, so the two lie apart.
        let bent = max(0.14 * length, 3 * metrics.gap)
        // Both ways: the gentlest last, under a node close above the line (Für Elise's C in a small room).
        var tries: [CGFloat] = both ? [bent, 0.6 * bent, 0.35 * bent, 1.6 * bent, 0.2 * bent]
            : [0, -0.2, 0.2, -0.27, 0.27, -0.35, 0.35].map { $0 * length }
        if let away {
            let side: CGFloat = (away.x - mid.x) * normal.x + (away.y - mid.y) * normal.y > 0 ? -1 : 1
            tries = [0.35, 0.27, 0.2].map { side * $0 * length } + tries
        }
        func arrow(_ offset: CGFloat) -> Arrow {
            // The control twice as far out as the curve's middle goes.
            let control = CGPoint(x: mid.x + normal.x * 2 * offset, y: mid.y + normal.y * 2 * offset)
            func edge(_ node: Node) -> CGPoint {
                let x = control.x - node.center.x, y = control.y - node.center.y
                let far = max(1, hypot(x, y))
                let out = node.radius + metrics.gap / 2
                return CGPoint(x: node.center.x + x / far * out, y: node.center.y + y / far * out)
            }
            return Arrow(step: 0, start: edge(a), control: control, end: edge(b), width: 1, pale: false, label: nil)
        }
        // How bad a try is: each node or bead it crosses, and far worse, leaving the room.
        func cost(_ arrow: Arrow) -> Int {
            let points = stride(from: 0.1, through: 0.9, by: 0.05).map { arrow.point(CGFloat($0)) }
            let crossed = obstacles.filter { $0.id != a.id && $0.id != b.id }.filter { node in
                points.contains { hypot($0.x - node.center.x, $0.y - node.center.y) < node.radius + metrics.gap / 2 }
            }.count
            return crossed + (points.allSatisfy { room.contains($0) } ? 0 : 1000)
        }
        let made = tries.map(arrow)
        return made.first { cost($0) == 0 } ?? made.min { cost($0) < cost($1) } ?? arrow(0)
    }
}
