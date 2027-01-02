import UIKit

/// The palette at the stylus' tip (behavior.md, 4.11.9; canvas ST-05…ST-07, ST-15, ST-21; #1303): whether it is open and where the
/// tip was, what its two arcs hold, and what a touch of them does to the pen. It opens by the squeeze (SheetStylus) or by the tip
/// held still on the sheet, which then writes nothing (`took`); it closes with a colour, a thickness or the eraser, with whatever
/// the stylus or a finger does beside it, by a second squeeze and by itself after the kit's time, though never while VoiceOver runs.
/// Where its arcs stand is PaletteArc's, how they look PolkaStylusPalette's.
@MainActor
final class StylusPalette: NSObject, ObservableObject {
    /// The outer arc's buttons, in turn: one more is a line here (#1303, ST-21).
    enum Item: String, CaseIterable {
        case back, pencil, marker, eraser, fill, place, note

        /// Those a PDF's pages have: no bars to fill, choose or write about.
        static let onPdf: [Item] = [.back, .pencil, .marker, .eraser]
    }

    /// The inner arc's: the colours of the tool in hand or, by its second touch, its thicknesses.
    enum Choice: Hashable {
        case ink(ScoreController.Ink), marker(MarkerInk), fill(HighlightInk), noFill, width(Int)
    }

    /// Where the stylus was as it opened, in the sheet's view, and which way its barrel lay, in degrees; nil where they are not known.
    struct Tip: Equatable {
        var at: CGPoint?
        var barrel: CGFloat?
    }

    /// The outer arc's buttons on its sheet: a PDF's pages have no bars to fill.
    let items: [Item]
    /// The most buttons its arcs have, whatever the tool.
    let most: PaletteArc.Most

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
    /// The sheet went to a step taken back or done again since the stylus last wrote: another page is not the musician's turn.
    private var went = false
    private var hold: Task<Void, Never>?
    private var going: Task<Void, Never>?
    /// The touch that closed it chose something on the notes: what was chosen before shows again.
    var unchoose: () -> Void = {}
    /// «Заметка»: a note at the bar under the tip, a point of the sheet's view; nil where it is not known.
    var note: (CGPoint?) -> Void = { _ in }
    private weak var stylus: (any SheetStylus)?
    private var pen: (any PenHolder)? { stylus?.pen }
    private let stays: TimeInterval

    init(items: [Item] = Item.allCases, stays: TimeInterval = PolkaStylusMeasure.paletteStays) {
        self.items = items
        most = PaletteArc.Most(outer: items.count, inner: max(ScoreController.Ink.allCases.count, items.contains(.fill) ? HighlightInk.allCases.count + 1 : 0))
        self.stays = stays
    }

    /// Follows the stylus' strokes. Once, as its sheet is made.
    func follow(_ stylus: any SheetStylus) {
        self.stylus = stylus
        stylus.ink?.follow(self, #selector(drew(_:)))
    }

    /// Follows what scrolls the sheet: a finger that moves it closes the palette.
    func follow(_ sheet: UIScrollView) {
        for gesture in [sheet.panGestureRecognizer, sheet.pinchGestureRecognizer].compactMap({ $0 }) {
            gesture.addTarget(self, action: #selector(moves(_:)))
        }
    }

    /// The sheet goes to a step taken back or done again: it stays open for the next «назад».
    func sheetGoes() {
        went = true
    }

    /// Another page shows.
    func pageTurned() {
        if !went { sheetChanged() }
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
        stylus?.hint.known()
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
            unchoose()
        case .place, .blank, .edgeTouched, .zoomSelection, .phraseMark, .partMark, .placeMark, .labelMark, .noteMarker, .checkFlag, .unreadPage, .differBar, .sign, .finger:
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
        // A finger that writes opens nothing; its touch only closes the open one.
        if !stroke.byPencil, stroke.state == .began { return closes() }
        switch stroke.state {
        case .began:
            came(to: Tip(at: point, barrel: stroke.barrel))
        case .changed:
            moved(to: point, still: InkSample.isDot(stroke.samples, within: PolkaStylusMeasure.paletteSlip))
        default:
            left()
        }
    }

    /// The stylus came to the sheet: held still from here it opens the palette, unless it leads something (StylusLead).
    func came(to tip: Tip) {
        closes()
        went = false
        last = tip.at
        hold = Task { [weak self] in
            try? await Task.sleep(for: .seconds(PolkaStylusMeasure.paletteHold))
            if !Task.isCancelled { self?.held(at: tip) }
        }
    }

    /// A stroke begins beside it.
    private func closes() {
        closedByStroke = open != nil
        close()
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
        guard let stylus, stylus.pen?.penOn == true, !stylus.leading else { return }
        took = true
        stylus.ink?.letGo()
        stylus.leads()
        opens(at: tip)
    }

    // MARK: - What it holds

    /// The inner arc's buttons now, in turn: none for the eraser, nor while a place is chosen.
    var choices: [Choice] {
        guard let pen = pen?.pen, !pen.placing else { return [] }
        return widths && pen.width != nil ? PenState.widths : pen.colours
    }

    func isChosen(_ item: Item) -> Bool {
        guard let pen = pen?.pen else { return false }
        return pen.placing ? item == .place : pen.inHand.rawValue == item.rawValue
    }

    func isChosen(_ choice: Choice) -> Bool {
        pen?.pen.has(choice) ?? false
    }

    /// A button of the outer arc: «назад» takes one step back, a tool is taken, touched again it shows its thicknesses or its
    /// colours again; the eraser, «Место» and «Заметка» close the palette.
    func press(_ item: Item) {
        waits()
        switch item {
        case .back: stylus?.back()
        case .pencil: take(.pencil)
        case .marker: take(.marker)
        case .fill:
            widths = false
            // For one movement, unless the panel's fill is on.
            if pen?.pen.filling == nil { pen?.pen.fill() } else { pen?.pen.endPlacing() }
        case .eraser:
            stylus?.takeEraser()
            close()
        case .place:
            pen?.takePlace()
            close()
        case .note:
            let tip = open?.at
            pen?.pen.endPlacing()
            close()
            note(tip)
        }
    }

    private func take(_ hand: PenState.Hand) {
        guard let pen else { return }
        widths = pen.pen.inHand == hand && !pen.pen.placing && !widths
        pen.pen.take(hand)
    }

    /// A colour or a thickness of the inner arc: taken, and the palette closes.
    func press(_ choice: Choice) {
        pen?.pen.take(choice)
        close()
    }

    /// Its band touched between two buttons: nothing, and it stays.
    func touched() {
        waits()
    }
}

/// The colours and the thicknesses of what is in hand, as the palette and the pencil's panel (PolkaPenSettings) offer them.
extension PenState {
    static let widths = PenSizes.pen.indices.map(StylusPalette.Choice.width)

    /// The colours of the tool in hand.
    var colours: [StylusPalette.Choice] { Self.colours(of: inHand) }

    /// The colours of a tool; the fill's, with the taking of it off; none for the eraser.
    static func colours(of hand: Hand) -> [StylusPalette.Choice] {
        switch hand {
        case .pencil: ScoreController.Ink.allCases.map(StylusPalette.Choice.ink)
        case .marker: MarkerInk.allCases.map(StylusPalette.Choice.marker)
        case .fill: HighlightInk.allCases.map(StylusPalette.Choice.fill) + [.noFill]
        case .eraser: []
        }
    }

    /// Whether it is chosen: of the tool in hand, or of `hand`.
    func has(_ choice: StylusPalette.Choice, of hand: Hand? = nil) -> Bool {
        switch choice {
        case .ink(let ink): pencil.ink == ink
        case .marker(let ink): marker.ink == ink
        case .fill(let ink): filling == .lay(ink)
        case .noFill: filling == .clear
        case .width(let width): self.width(of: hand ?? inHand) == width
        }
    }

    /// Chosen for the tool in hand, or for `hand`, which it does not take in hand.
    mutating func take(_ choice: StylusPalette.Choice, of hand: Hand? = nil) {
        switch choice {
        case .ink(let ink): setInk(ink)
        case .marker(let ink): setInk(ink)
        case .fill(let ink): fill(.lay(ink))
        case .noFill: fill(.clear)
        case .width(let width): setWidth(width, of: hand ?? inHand)
        }
    }
}
