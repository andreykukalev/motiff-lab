import Foundation

/// The pen's one active tool (v0.5.2, #495 UX-06): the pencil, the marker (the highlighter) or the eraser, never two at once. A
/// thickness or a colour is a setting of the tool, never a tool; the fill of bars is none either, as it is for one movement alone
/// (`PenState.filling`).
enum ActiveTool: String, CaseIterable, Equatable {
    case pencil, marker, eraser

    var hand: PenState.Hand {
        switch self {
        case .pencil: .pencil
        case .marker: .marker
        case .eraser: .eraser
        }
    }
}

/// The marker's colours, by their names in the project file, as the palette has them in turn (canvas ST-06): yellow, blue, pink
/// and green.
enum MarkerInk: String, CaseIterable, Equatable, Sendable {
    case amber, blue, pink, forest
}

/// What the stylus' next movement does to the bars it goes over (behavior.md, 4.11.9): a colour laid, or taken off.
enum BarFill: Equatable, Sendable {
    case lay(HighlightInk)
    case clear

    /// The colour as the score's page is told it (page-lead.ts).
    var pageName: String {
        switch self {
        case .lay(let ink): ink.rawValue
        case .clear: "none"
        }
    }
}

/// What a tool keeps while another one is chosen: its thickness (an index into PenSizes) and its colour.
struct ToolSettings<Ink: Equatable>: Equatable {
    var width: Int
    var ink: Ink
}

/// The pen's whole state (#495 UX-06): the active tool, the one before it (for the eraser's way back and the Pencil's
/// «switch to previous»), each tool's own settings, and the fill the next movement lays. Every highlight in the palette is read
/// from here, so what shows as chosen cannot disagree. Pure: no view, no device.
struct PenState: Equatable {
    private(set) var active: ActiveTool
    private(set) var previous: ActiveTool
    private(set) var pencil: ToolSettings<ScoreController.Ink>
    private(set) var marker: ToolSettings<MarkerInk>
    /// The colour the fill lays, pink the first time.
    private(set) var fillInk: HighlightInk
    /// The next movement fills bars, or takes their colour off; nil while the stylus does what its tool does. The tool stays in
    /// hand under it, and nothing keeps it: a piece opens writing.
    private(set) var filling: BarFill?
    /// The fill is the panel's tool: every movement fills, until another tool is taken. The palette's is for one movement.
    private(set) var fillLasts = false
    /// The next movement chooses a place («Место» of the palette, ST-10), over whatever is in hand, which stays as it was.
    private(set) var placing = false

    init(
        active: ActiveTool = .pencil, previous: ActiveTool = .eraser,
        pencil: ToolSettings<ScoreController.Ink> = ToolSettings(width: PenSizes.defaultWidth, ink: .graphite),
        marker: ToolSettings<MarkerInk> = ToolSettings(width: PenSizes.defaultWidth, ink: .amber),
        fillInk: HighlightInk = .pink
    ) {
        self.active = active
        self.previous = previous
        self.pencil = ToolSettings(width: Self.valid(pencil.width), ink: pencil.ink)
        self.marker = ToolSettings(width: Self.valid(marker.width), ink: marker.ink)
        self.fillInk = fillInk
    }

    /// What is in hand, as the palette and the capsule show it: a tool, or the fill over it.
    enum Hand: String, CaseIterable, Equatable {
        case pencil, marker, eraser, fill
    }

    var inHand: Hand {
        if filling != nil { return .fill }
        return active.hand
    }

    /// What stays in hand: the tool, or the panel's fill.
    var lasting: Hand { fillLasts ? .fill : active.hand }

    /// The writing tool in hand, or the one before the eraser.
    var writing: ActiveTool {
        guard active == .eraser else { return active }
        return previous == .eraser ? .pencil : previous
    }

    /// Takes one of them in hand to stay; the fill in the colour laid last, unless one is laid already.
    mutating func take(_ hand: Hand) {
        switch hand {
        case .pencil: choose(.pencil)
        case .marker: choose(.marker)
        case .eraser: choose(.eraser)
        case .fill:
            if filling == nil { fill() } else { placing = false }
            fillLasts = true
        }
    }

    /// The thickness of the tool in hand.
    var width: Int? { width(of: inHand) }

    /// The thickness of a tool; the eraser and the fill have none.
    func width(of hand: Hand) -> Int? {
        switch hand {
        case .pencil: pencil.width
        case .marker: marker.width
        case .eraser, .fill: nil
        }
    }

    /// What a stroke written now is: the pencil or the marker in its colour, or the eraser.
    var stroke: ScoreController.Tool {
        switch active {
        case .pencil: .pen(pencil.ink)
        case .marker: .highlighter(marker.ink)
        case .eraser: .eraser
        }
    }

    /// A tool chosen: it becomes the one tool, and the one it replaces is the way back. Each keeps its settings. The next
    /// movement is its own, not the fill's.
    mutating func choose(_ tool: ActiveTool) {
        endFill()
        guard tool != active else { return }
        previous = active
        active = tool
    }

    /// The Pencil's «switch to eraser»: to the eraser, or from it back to the tool before.
    mutating func toggleEraser() {
        choose(active == .eraser ? writing : .eraser)
    }

    /// Back from the eraser to the writing tool before it, with its colour and thickness: the eraser's sign on the margin tapped, a fill taken.
    mutating func writeOnChoosing() {
        if active == .eraser { choose(writing) }
    }

    /// The Pencil's «switch to previous»: the tool before, and the one now becomes the way back.
    mutating func choosePrevious() {
        choose(previous)
    }

    /// A thickness for the tool in hand.
    mutating func setWidth(_ width: Int) { setWidth(width, of: inHand) }

    /// A thickness for a tool. It never changes the tool in hand; the eraser and the fill have none, so there it does nothing.
    mutating func setWidth(_ width: Int, of hand: Hand) {
        guard PenSizes.pen.indices.contains(width) else { return }
        switch hand {
        case .pencil: pencil.width = width
        case .marker: marker.width = width
        case .eraser, .fill: break
        }
    }

    /// A colour for the pencil. It never changes the tool.
    mutating func setInk(_ ink: ScoreController.Ink) {
        pencil.ink = ink
    }

    /// A colour for the marker. It never changes the tool.
    mutating func setInk(_ ink: MarkerInk) {
        marker.ink = ink
    }

    /// What the next movement does to the bars, the colour laid last unless another is chosen; a colour laid is kept for the next
    /// time, taking it off is not. The eraser is left for it: after it the stylus writes.
    mutating func fill(_ fill: BarFill? = nil) {
        writeOnChoosing()
        if case .lay(let ink) = fill { fillInk = ink }
        filling = fill ?? .lay(fillInk)
        placing = false
    }

    /// The movement is over, or is not wanted: the stylus does again what it did before.
    mutating func endFill() {
        filling = nil
        fillLasts = false
        placing = false
    }

    /// The next movement chooses a place.
    mutating func place() {
        placing = true
    }

    /// The place is chosen, or not wanted: what was in hand goes on, the eraser too.
    mutating func endPlacing() {
        placing = false
    }

    private static func valid(_ width: Int) -> Int {
        PenSizes.pen.indices.contains(width) ? width : PenSizes.defaultWidth
    }
}

/// The pen's state kept on the device and shared by the score and a PDF's pages (#479 item 11): PDF | Notes and opening
/// a piece again keep the tool and the settings the player chose instead of going back to graphite. The tool is kept
/// as before UX-06 ("pen.graphite" and the other inks, "highlighter" or "eraser"), so an iPad updated keeps its pen. The fill
/// or the place waiting for its movement is not kept.
enum PenMemory {
    static let toolKey = "motiff.pen.tool"
    static let previousKey = "motiff.pen.previous"
    static let inkKey = "motiff.pen.ink"
    static let markerInkKey = "motiff.pen.ink.highlighter"
    static let penWidthKey = "motiff.pen.width.pen"
    static let highlighterWidthKey = "motiff.pen.width.highlighter"
    static let fillInkKey = "motiff.pen.barColour"

    /// How a tool is kept: the pencil with its ink, the highlighter or the eraser.
    static func code(_ tool: ActiveTool, ink: ScoreController.Ink) -> String {
        switch tool {
        case .pencil: "pen.\(ink.rawValue)"
        case .marker: "highlighter"
        case .eraser: "eraser"
        }
    }

    /// The tool a kept code names, with the pencil's ink when it names one; nil for anything else.
    static func tool(_ code: String?) -> (tool: ActiveTool, ink: ScoreController.Ink?)? {
        guard let code else { return nil }
        if code == "highlighter" { return (.marker, nil) }
        if code == "eraser" { return (.eraser, nil) }
        guard code.hasPrefix("pen."), let ink = ScoreController.Ink(rawValue: String(code.dropFirst(4))) else { return nil }
        return (.pencil, ink)
    }

    /// The state last kept on this device; the graphite pencil, medium, the first time.
    static func saved(in defaults: UserDefaults = .standard) -> PenState {
        let active = tool(defaults.string(forKey: toolKey))
        let previous = tool(defaults.string(forKey: previousKey))
        let ink = defaults.string(forKey: inkKey).flatMap(ScoreController.Ink.init(rawValue:)) ?? active?.ink ?? previous?.ink
        return PenState(
            // An older version's colour bars, no tool now, leave the tool before them.
            active: active?.tool ?? previous?.tool ?? .pencil, previous: previous?.tool ?? .eraser,
            pencil: ToolSettings(width: savedWidth(highlighter: false, in: defaults), ink: ink ?? .graphite),
            marker: ToolSettings(width: savedWidth(highlighter: true, in: defaults),
                                 ink: defaults.string(forKey: markerInkKey).flatMap(MarkerInk.init(rawValue:)) ?? .amber),
            fillInk: defaults.string(forKey: fillInkKey).flatMap(HighlightInk.init(rawValue:)) ?? .pink
        )
    }

    /// The thickness last kept for the pencil or, with `highlighter`, the marker; the middle one the first time.
    static func savedWidth(highlighter: Bool, in defaults: UserDefaults = .standard) -> Int {
        let key = highlighter ? highlighterWidthKey : penWidthKey
        guard defaults.object(forKey: key) != nil else { return PenSizes.defaultWidth }
        let width = defaults.integer(forKey: key)
        return PenSizes.pen.indices.contains(width) ? width : PenSizes.defaultWidth
    }

    static func keep(_ state: PenState, in defaults: UserDefaults = .standard) {
        defaults.set(code(state.active, ink: state.pencil.ink), forKey: toolKey)
        defaults.set(code(state.previous, ink: state.pencil.ink), forKey: previousKey)
        defaults.set(state.pencil.ink.rawValue, forKey: inkKey)
        defaults.set(state.marker.ink.rawValue, forKey: markerInkKey)
        defaults.set(state.pencil.width, forKey: penWidthKey)
        defaults.set(state.marker.width, forKey: highlighterWidthKey)
        defaults.set(state.fillInk.rawValue, forKey: fillInkKey)
    }
}
