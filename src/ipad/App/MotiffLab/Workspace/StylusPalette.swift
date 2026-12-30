import UIKit

/// The palette at the stylus' tip (behavior.md, 4.11.9; canvas ST-05…ST-07, ST-15, ST-21; #1303): whether it is open and where the
/// tip was, what its two arcs hold, and what a touch of them does to the pen. It opens by the squeeze (ScoreStylus) or by the tip
/// held still on the sheet, which then writes nothing (`took`); it closes with a colour, a thickness or the eraser, with whatever
/// the stylus or a finger does beside it, by a second squeeze and by itself after the kit's time, though never while VoiceOver runs.
/// Where its arcs stand is PaletteArc's, how they look PolkaStylusPalette's.
@MainActor
final class StylusPalette: NSObject, ObservableObject {
    /// The outer arc's buttons, in turn: one more is a line here (#1303, ST-21).
    enum Item: String, CaseIterable {
        case back, pencil, marker, eraser, fill
    }

    /// The inner arc's: the colours of the tool in hand or, by its second touch, its thicknesses.
    enum Choice: Hashable {
        case ink(ScoreController.Ink), marker(MarkerInk), fill(HighlightInk), noFill, width(Int)
    }

    /// Where the stylus was as it opened, in the notes' view, and which way its barrel lay, in degrees; nil where they are not known.
    struct Tip: Equatable {
        var at: CGPoint?
        var barrel: CGFloat?
    }

    /// The most buttons its arcs have, whatever the tool.
    static let most = PaletteArc.Most(outer: Item.allCases.count, inner: max(ScoreController.Ink.allCases.count, HighlightInk.allCases.count + 1))

    /// The palette is open, from here; nil: closed.
    @Published private(set) var open: Tip?
    /// The inner arc has the thicknesses of the tool in hand.
    @Published private(set) var widths = false
    /// The touch on the sheet opened it: the rest of it is no stroke.
    private(set) var took = false
    /// The stylus came down beside it and so closed it.
    private var closedByStroke = false
    /// Where the stylus last wrote.
    private var last: CGPoint?
    private var hold: Task<Void, Never>?
    private var going: Task<Void, Never>?
    private weak var score: ScoreController?
    private let stays: TimeInterval

    init(stays: TimeInterval = PolkaStylusMeasure.paletteStays) {
        self.stays = stays
    }

    /// Follows the score's pen. Once, as the score is made.
    func follow(_ score: ScoreController) {
        self.score = score
        score.ink.follow(self, #selector(drew(_:)))
        let sheet = score.webView.scrollView
        for gesture in [sheet.panGestureRecognizer, sheet.pinchGestureRecognizer].compactMap({ $0 }) {
            gesture.addTarget(self, action: #selector(moves(_:)))
        }
    }

    /// A finger moves the sheet.
    @objc private func moves(_ gesture: UIGestureRecognizer) {
        if gesture.state == .began { sheetChanged() }
    }

    // MARK: - Opening and closing

    /// The squeeze: opens it at the tip, where the iPad knows it, else where the stylus last wrote; closes the open one.
    func squeezed(at tip: Tip) {
        if open == nil {
            opens(at: Tip(at: tip.at ?? last, barrel: tip.barrel))
        } else {
            close()
        }
    }

    private func opens(at tip: Tip) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        widths = false
        open = tip
        score?.stylus.hint.known()
        waits()
    }

    func close() {
        going?.cancel()
        if open != nil { open = nil }
    }

    /// The sheet is another size or shows another page: what was at a point of it is no longer there.
    func sheetChanged() {
        last = nil
        close()
    }

    /// It goes after the kit's time without a touch.
    private func waits() {
        going?.cancel()
        going = Task { [weak self, stays] in
            try? await Task.sleep(for: .seconds(stays))
            if !Task.isCancelled, !UIAccessibility.isVoiceOverRunning { self?.close() }
        }
    }

    /// Whether an event of the page is a finger's touch of the sheet beside the open palette, which only closes it.
    func takes(_ event: PageEvent) -> Bool {
        guard open != nil else { return false }
        switch event {
        case .chosen, .bar, .cleared, .picked:
            close()
            Task { [score] in await score?.showSelection() }
        case .place, .blank, .wayBack, .edgeTouched, .zoomSelection, .phraseMark, .partMark, .placeMark, .labelMark, .checkFlag, .unreadPage, .differBar, .sign, .finger:
            close()
        default:
            return false
        }
        return true
    }

    /// Whether the stroke of `samples` only closed it: a dot beside it, which writes and rubs out nothing.
    func onlyClosed(_ samples: [InkSample]) -> Bool {
        closedByStroke && InkSample.isDot(samples, within: PolkaStylusMeasure.stroke)
    }

    // MARK: - The tip held

    @objc private func drew(_ stroke: InkGesture) {
        guard let point = stroke.samples.last?.point else { return }
        switch stroke.state {
        case .began:
            if stroke.byPencil { came(to: Tip(at: point, barrel: stroke.barrel)) }
        case .changed:
            moved(to: point, still: InkSample.isDot(stroke.samples, within: PolkaStylusMeasure.paletteSlip))
        default:
            left()
        }
    }

    /// The stylus came to the sheet: held still from here it opens the palette, unless it leads something (StylusLead).
    func came(to tip: Tip) {
        closedByStroke = open != nil
        close()
        last = tip.at
        hold = Task { [weak self] in
            try? await Task.sleep(for: .seconds(PolkaStylusMeasure.paletteHold))
            if !Task.isCancelled { self?.held(at: tip) }
        }
    }

    /// It moved; `still` while it is as near its first point as a hand holds it.
    func moved(to point: CGPoint, still: Bool) {
        last = point
        if !still { hold?.cancel() }
    }

    func left() {
        hold?.cancel()
        took = false
    }

    /// Held long enough: what the touch wrote or rubbed out so far goes, and the palette opens.
    private func held(at tip: Tip) {
        guard let score, score.penModel.penOn, score.stylus.lead.what == nil else { return }
        took = true
        score.ink.letGo()
        score.stylus.leads()
        opens(at: tip)
    }

    // MARK: - What it holds

    /// The inner arc's buttons now, in turn: none for the eraser.
    var choices: [Choice] {
        guard let pen = score?.penModel.pen else { return [] }
        if pen.filling != nil { return HighlightInk.allCases.map(Choice.fill) + [.noFill] }
        if widths { return PenSizes.pen.indices.map(Choice.width) }
        return switch pen.active {
        case .pencil: ScoreController.Ink.allCases.map(Choice.ink)
        case .marker: MarkerInk.allCases.map(Choice.marker)
        case .eraser: []
        }
    }

    func isChosen(_ item: Item) -> Bool {
        guard let pen = score?.penModel.pen else { return false }
        return switch item {
        case .back: false
        case .fill: pen.filling != nil
        case .pencil: pen.filling == nil && pen.active == .pencil
        case .marker: pen.filling == nil && pen.active == .marker
        case .eraser: pen.filling == nil && pen.active == .eraser
        }
    }

    func isChosen(_ choice: Choice) -> Bool {
        guard let pen = score?.penModel.pen else { return false }
        return switch choice {
        case .ink(let ink): pen.pencil.ink == ink
        case .marker(let ink): pen.marker.ink == ink
        case .fill(let ink): pen.filling == .lay(ink)
        case .noFill: pen.filling == .clear
        case .width(let width): pen.width == width
        }
    }

    /// A button of the outer arc: «назад» takes one step back, a tool is taken, touched again it shows its thicknesses or its
    /// colours again; the eraser closes the palette.
    func press(_ item: Item) {
        guard let score else { return }
        waits()
        switch item {
        case .back: score.stylus.back()
        case .pencil, .marker: take(item == .pencil ? .pencil : .marker, in: score.penModel)
        case .fill:
            widths = false
            if score.penModel.pen.filling == nil { score.penModel.pen.fill() }
        case .eraser:
            score.stylus.takeEraser()
            close()
        }
    }

    private func take(_ tool: ActiveTool, in pen: PenModel) {
        widths = pen.pen.filling == nil && pen.pen.active == tool && !widths
        pen.pen.choose(tool)
    }

    /// A colour or a thickness of the inner arc: taken, and the palette closes.
    func press(_ choice: Choice) {
        guard let pen = score?.penModel else { return }
        switch choice {
        case .ink(let ink): pen.pen.setInk(ink)
        case .marker(let ink): pen.pen.setInk(ink)
        case .fill(let ink): pen.pen.fill(.lay(ink))
        case .noFill: pen.pen.fill(.clear)
        case .width(let width): pen.pen.setWidth(width)
        }
        close()
    }

    /// Its band touched between two buttons: nothing, and it stays.
    func touched() {
        waits()
    }
}
