import PDFKit
import UIKit

/// A stroke on a PDF's page, as music-core answers `document.marks` (0023, `DocumentMarks`): the pencil layer's shape with
/// the page in place of the bar. U is across from the page's left edge (0 to 1), V down from its top edge in the page's
/// own spaces (a hundred and twentieth of its width); the points after the first are dx, dy in spaces and a pressure. A
/// stroke begun beside the page (U below 0 or above 1) is in its "left" or "right" margin (v0.4, within contract 12): the
/// page is its own line, so it is drawn where it was written either way.
struct DocumentStroke: Identifiable, Equatable, Sendable {
    var id: String
    var tool: String
    var colour: String
    var size: Double
    var page: Int
    var u: Double
    var v: Double
    var points: [Double]
    var pressure: Double
    /// "left" or "right" for a stroke begun in a margin, as music-core answers it; nil for one begun on the page (and an
    /// unknown value, as pencil-marks.ts drops it).
    var margin: String? = nil

    /// A page's width in its own spaces, as the web app's PDF frames are.
    static let spacesAcross = 120.0

    static func list(_ marks: Any?) -> [DocumentStroke] {
        let ink = (marks as? [String: Any])?["ink"] as? [[String: Any]] ?? []
        func number(_ value: Any?) -> Double? { (value as? NSNumber)?.doubleValue }
        return ink.compactMap { entry in
            guard let id = entry["id"] as? String, let page = number(entry["page"]), let u = number(entry["u"]), let v = number(entry["v"]) else { return nil }
            return DocumentStroke(
                id: id, tool: entry["tool"] as? String ?? "pen", colour: entry["colour"] as? String ?? "graphite",
                size: number(entry["size"]) ?? 0.16, page: Int(page), u: u, v: v,
                points: (entry["points"] as? [Any] ?? []).compactMap(number), pressure: number(entry["pressure"]) ?? 0.5,
                margin: (entry["margin"] as? String).flatMap { ["left", "right"].contains($0) ? $0 : nil }
            )
        }
    }

    /// The stroke's points in the page's own coordinates (PDF points, origin at the bottom left).
    func path(in box: CGRect) -> [CGPoint] {
        let space = box.width / Self.spacesAcross
        let start = CGPoint(x: box.minX + u * box.width, y: box.maxY - v * space)
        var path = [start]
        var index = 0
        while index + 1 < points.count {
            path.append(CGPoint(x: start.x + points[index] * space, y: start.y - points[index + 1] * space))
            index += 3
        }
        return path
    }

    /// The stroke's points in the page's own coordinates with their pressure, for its outline (InkOutline).
    func samples(in box: CGRect) -> [InkSample] {
        let located = path(in: box)
        return located.indices.map { index in
            let at = index * 3 - 1
            return InkSample(located[index], pressure: index == 0 || at >= points.count ? pressure : points[at])
        }
    }

    /// The stroke's half-thickness on the page at pressure 0.5, in the page's points.
    func radius(in box: CGRect) -> Double {
        max(0.25, size * box.width / Self.spacesAcross / 2)
    }

    /// The stroke as music-core takes it (`document.ink.add`) and answers it.
    var fields: [String: Any] {
        var fields: [String: Any] = [
            "id": id, "tool": tool, "colour": colour, "size": size, "page": page,
            "u": u, "v": v, "points": points, "pressure": pressure,
        ]
        if let margin { fields["margin"] = margin }
        return fields
    }

    /// A new stroke's id, as the strokes written here have.
    static func newId() -> String {
        "pk_" + UUID().uuidString.prefix(12).lowercased()
    }

    /// The margin a stroke begun at `u` across its page is in: "left" before the page's left edge, "right" past its right.
    static func margin(u: Double) -> String? {
        u < 0 ? "left" : u > 1 ? "right" : nil
    }
}

extension DocumentStroke {
    /// A stroke of the points the pen gave, in the page's own coordinates, on the page they start on; nil without points.
    init?(id: String, tool: String, colour: String, size: Double, page: Int, box: CGRect, points: [(CGPoint, Double)]) {
        guard let first = points.first else { return nil }
        let space = box.width / Self.spacesAcross
        var values: [Double] = []
        for (point, pressure) in points.dropFirst() {
            values += [(point.x - first.0.x) / space, (first.0.y - point.y) / space, pressure]
        }
        if values.isEmpty { values = [0, 0, first.1] }
        let u = Double((first.0.x - box.minX) / box.width)
        self.init(
            id: id, tool: tool, colour: colour, size: size, page: page, u: u, v: Double((box.maxY - first.0.y) / space),
            points: values, pressure: first.1, margin: Self.margin(u: u)
        )
    }

    /// What is left of a stroke: the points, in the page's own coordinates, in the stroke's tool, ink and size.
    init?(id: String, like stroke: DocumentStroke, box: CGRect, samples: [InkSample]) {
        self.init(id: id, tool: stroke.tool, colour: stroke.colour, size: stroke.size, page: stroke.page, box: box, points: samples.map { ($0.point, $0.pressure) })
    }
}

/// The eraser on a PDF's page while it is pressed (BUG-05): each move cuts the strokes it passes over at once, from where
/// the last move left off (InkSplit), and the page shows what it has done (`shown`); when it lifts, the strokes it cut go
/// and the pieces are kept, as one step. A piece cut again is replaced in turn; only a kept stroke is in `removed`.
struct PageEraser {
    /// The page it is on, from 1, the page's box, and how far it reaches from its path, in the page's points.
    let page: Int
    let box: CGRect
    let reach: Double
    /// The kept strokes it cut, whole, to take away when it lifts and to put back on Undo.
    private(set) var removed: [DocumentStroke] = []
    /// What is left of them, not kept yet.
    private(set) var pieces: [DocumentStroke] = []
    /// Where it was at the last move, in the page's coordinates.
    private var last: CGPoint?

    init(page: Int, box: CGRect, reach: Double) {
        self.page = page
        self.box = box
        self.reach = reach
    }

    /// The strokes as they look now: those given without the ones it cut (or pieces already kept), and the pieces.
    func shown(_ strokes: [DocumentStroke]) -> [DocumentStroke] {
        guard !removed.isEmpty || !pieces.isEmpty else { return strokes }
        let gone = Set(removed.map(\.id) + pieces.map(\.id))
        return strokes.filter { !gone.contains($0.id) } + pieces
    }

    /// The eraser moved on to these points, in the page's coordinates: whether it cut anything.
    mutating func move(to points: [CGPoint], over strokes: [DocumentStroke]) -> Bool {
        guard let end = points.last else { return false }
        let path = (last.map { [$0] } ?? []) + points
        last = end
        var cut = false
        for stroke in shown(strokes) where stroke.page == page {
            guard let left = InkSplit.pieces(stroke.samples(in: box), radius: stroke.radius(in: box), path: path, reach: reach) else { continue }
            cut = true
            if let index = pieces.firstIndex(where: { $0.id == stroke.id }) {
                pieces.remove(at: index)
            } else {
                removed.append(stroke)
            }
            pieces += left.compactMap { DocumentStroke(id: DocumentStroke.newId(), like: stroke, box: box, samples: $0) }
        }
        return cut
    }
}

/// Strokes drawn by PDFKit with their page, kept only in memory: the PDF is never written back, the strokes live in the
/// project. Each is InkOutline's shape, as the stroke looked while it was written (#479 item 7). A pen stroke is one mark
/// in its ink, with its pressure and the pencil's grain, tiled from the page's top left corner as the stroke written was.
/// All the highlighter's strokes on a page are one mark, a single layer: drawn opaque together, each in its colour, then laid on
/// the page once at the highlighter's alpha, so where strokes overlap the colour is as light as anywhere else (#479 item 9).
final class InkMark: PDFAnnotation {
    private var outlines: [InkPaint.Outline] = []
    private(set) var strokes: [DocumentStroke] = []
    /// The alpha the layer is laid at: 1 for the pen, the highlighter's for its layer.
    private var layerAlpha: CGFloat = 1
    private var grain: (origin: CGPoint, tile: CGFloat)?

    /// The marks a page's strokes are drawn as: each pen stroke on its own, the highlighter's strokes as one layer.
    static func marks(_ strokes: [DocumentStroke], on page: PDFPage) -> [InkMark] {
        let highlights = strokes.filter { $0.tool == "highlighter" }
        let written = strokes.filter { $0.tool != "highlighter" }
        let pens = InkProbe.one ? (written.isEmpty ? [] : [InkMark(written, on: page)]) : written.map { InkMark([$0], on: page) }
        return highlights.isEmpty ? pens : [InkMark(highlights, on: page)] + pens
    }

    /// The strokes as one mark, all of the first one's tool, each in its colour.
    init(_ strokes: [DocumentStroke], on page: PDFPage, made: [String: InkPaint.Outline] = [:]) {
        let box = page.bounds(for: .cropBox)
        let highlighter = strokes.first?.tool == "highlighter"
        // The page is paper in both appearances, so the inks are the daylight ones.
        let outlines = strokes.map { stroke in
            made[stroke.id] ?? InkPaint.Outline(path: InkOutline.path(stroke.samples(in: box), radius: stroke.radius(in: box), followsPressure: !highlighter),
                             colour: (highlighter ? InkPaint.marker(stroke.colour) : InkPaint.pen(stroke.colour)).uiColor.cgColor)
        }
        let bounds = outlines.reduce(CGRect.null) { $0.union($1.path.boundingBoxOfPath) }.insetBy(dx: -2, dy: -2)
        super.init(bounds: bounds.isNull ? .zero : bounds, forType: .square, withProperties: nil)
        self.outlines = outlines
        self.strokes = strokes
        if highlighter {
            layerAlpha = PenSizes.highlighterAlpha
        } else {
            // The page's coordinates run up from its bottom edge: the first tile's bottom is a tile below the top.
            grain = (origin: CGPoint(x: box.minX, y: box.maxY - InkPaint.tile), tile: InkPaint.tile)
        }
        shouldDisplay = true
        shouldPrint = false
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    override func draw(with box: PDFDisplayBox, in context: CGContext) {
        guard !outlines.isEmpty else { return }
        let began = DispatchTime.now().uptimeNanoseconds
        context.saveGState()
        if InkProbe.clips { context.clip(to: bounds) }
        InkPaint.fill(outlines, alpha: layerAlpha, grain: grain, in: context)
        context.restoreGState()
        InkProbe.drew(DispatchTime.now().uptimeNanoseconds - began, context.boundingBoxOfClipPath, context.ctm.a)
    }

    /// The page with these strokes: what of its marks is the same stays.
    static func put(_ strokes: [DocumentStroke], on page: PDFPage) {
        let have = page.annotations.compactMap { $0 as? InkMark }
        let highlights = strokes.filter { $0.tool == "highlighter" }, written = strokes.filter { $0.tool != "highlighter" }
        var wanted = highlights.isEmpty ? [] : [highlights]
        if InkProbe.one { wanted += written.isEmpty ? [] : [written] } else { wanted += written.map { [$0] } }
        var asked = Set(wanted.map { $0.map(\.id) })
        // The highlighter's layer lies under the pen's strokes: where it changes, they go over it again.
        if !highlights.isEmpty, !have.contains(where: { $0.strokes.map(\.id) == highlights.map(\.id) }) { asked = [] }
        let kept = have.filter { asked.contains($0.strokes.map(\.id)) }, stays = Set(kept.map { $0.strokes.map(\.id) })
        let made = Dictionary(have.flatMap { mark in zip(mark.strokes.map(\.id), mark.outlines) }) { first, _ in first }
        have.filter { !asked.contains($0.strokes.map(\.id)) }.forEach(page.removeAnnotation)
        wanted.filter { !stays.contains($0.map(\.id)) }.forEach { page.addAnnotation(InkMark($0, on: page, made: made)) }
    }
}

enum InkProbe {
    nonisolated(unsafe) static var clips = false
    nonisolated(unsafe) static var differs = false
    nonisolated(unsafe) static var one = false
    nonisolated(unsafe) private static var count = 0
    nonisolated(unsafe) private static var total: UInt64 = 0
    nonisolated(unsafe) private static var most: UInt64 = 0
    nonisolated(unsafe) private static var onMain = 0
    nonisolated(unsafe) private static var clip = CGRect.zero
    nonisolated(unsafe) private static var scales: Set<String> = []
    @MainActor static weak var library: LibraryModel?
    @MainActor static var leave: (OpenPiece) -> Void = { _ in }
    nonisolated(unsafe) static var opensNotes = false
    private static let lock = NSLock()

    static func drew(_ time: UInt64, _ box: CGRect, _ scale: CGFloat) {
        lock.lock()
        if scales.count < 12 { scales.insert("\(Thread.isMainThread ? "main" : "tile") \(String(format: "%.2f", scale))") }
        count += 1
        total += time
        if time > most { (most, clip) = (time, box) }
        if Thread.isMainThread { onMain += 1 }
        lock.unlock()
    }

    static func take() -> String {
        lock.lock()
        defer {
            (count, total, most, onMain, scales) = (0, 0, 0, 0, [])
            lock.unlock()
        }
        return "draws \(count) (main \(onMain)), all \(total / 1_000_000) ms, most \(most / 1_000_000) ms in \(Int(clip.width))x\(Int(clip.height)), ctm \(scales.sorted())"
    }
}
