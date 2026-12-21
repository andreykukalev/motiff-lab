import Foundation

/// Who does what on the score and on a PDF's pages (#479 item 18, the approved mockup v0.5.2, product spec
/// interaction-modes, «Стилус следует инструменту»). A finger moves around the music: it scrolls, pinches and taps. The
/// stylus does what the chosen tool does: in Navigate it moves the music as a finger does, in Select it selects by
/// beats, with the Pen it writes. A finger never writes while the iPad is used with a stylus. Without one (the iPad's
/// setting «Only draw with Apple Pencil» off) one finger takes the tool and two fingers scroll, so every tool works with
/// a finger alone. Under the modes only Select makes, changes or clears a selection (v0.5.7, #543 2-4, the lead's decisions
/// 1-3): its handles show and move only there; in Navigate, and with the Pen for a pointer that does not write, a long
/// press puts the black playhead at the place under it and never selects. The playheads' handles move with a finger in any
/// tool and with the stylus wherever it does not write: with the Pen the stylus writes everywhere, at the handles too
/// (#511 4.1). The same rules hold in Notes and on a PDF, where nothing can be selected.
struct InputRules: Equatable, Sendable {
    /// The tool chosen in the bar.
    enum Tool: Equatable, Sendable {
        case navigate, select, edit, pen

        /// The bar's choice: the Pen while it is on, else the mode.
        init(mode: InteractionMode, penOn: Bool) {
            if penOn {
                self = .pen
                return
            }
            switch mode {
            case .navigate: self = .navigate
            case .select: self = .select
            case .edit: self = .edit
            case .pen: self = .pen
            }
        }
    }

    enum Pointer: String, CaseIterable, Sendable {
        case finger, stylus

        /// The pointer type the page's pointer events name it by.
        var pageName: String { self == .finger ? "touch" : "pen" }
    }

    enum Surface: Sendable {
        case notes, pdf
    }

    /// How a press starts a selection on the score: at once, after a long press, by the kit «Полка»'s touch (a handle at
    /// once, a bar by a double tap or a hold, Scripts/selection/selection-places.ts), or not at all.
    enum SelectStart: String, Sendable {
        case now, longPress, touch, none
    }

    /// Whose gesture table the score follows: the bar's modes, or the kit «Полка»'s (2.0, design/polka/kit-rules.ru.md):
    /// one tool for every pointer, the stylus going as a finger does, so a tap sets the sound's place, a double tap or a
    /// hold chooses a bar, a drag after the hold chooses bars, a handle moves at once and one finger scrolls.
    enum Gestures: Sendable {
        case modes, kit
    }

    /// Whether the iPad is used with a stylus: the iPad's own setting «Only draw with Apple Pencil»
    /// (`UIPencilInteraction.prefersPencilOnlyDrawing`), as the mockup decided.
    var stylus: Bool
    var tool: Tool
    var surface: Surface = .notes
    /// The colour the Pen's colour bars lay ("amber", …) while they are its tool (finding 31); nil for any other tool. The
    /// pointers that take the Pen then colour through the page, as Select selects, instead of writing a stroke.
    var colour: String?
    var gestures: Gestures = .modes
    /// Whether the place's edges show their handles, the rings a press takes in a touch target of their own (kit rules,
    /// «Лист на пюпитре»: only while the place's panel is open). Without them an edge is still taken at its line.
    var placeHandles = true

    /// The tool as this surface has it: a PDF has no bars to select or notes to edit, so there they move the pages.
    var effectiveTool: Tool {
        surface == .pdf && (tool == .select || tool == .edit) ? .navigate : tool
    }

    /// Whether a pointer is a finger in the rules: without a stylus the Pencil, if there is one, goes as a finger does.
    private func actsAsFinger(_ pointer: Pointer) -> Bool {
        pointer == .finger || !stylus || gestures == .kit
    }

    /// Whether the pointer writes with the pen.
    func writes(_ pointer: Pointer) -> Bool {
        guard effectiveTool == .pen else { return false }
        return stylus ? pointer == .stylus : true
    }

    /// Whether the pointer colours bars (finding 31): one that takes the Pen while its tool is the colour bars, on the notes.
    func colours(_ pointer: Pointer) -> Bool {
        colour != nil && surface == .notes && writes(pointer)
    }

    /// Whether the pen's own gesture (InkInput) takes the pointer: one that writes, unless it colours through the page.
    func inks(_ pointer: Pointer) -> Bool {
        writes(pointer) && !colours(pointer)
    }

    /// Whether the pointer scrolls the music (with as many fingers as `scrollFingers` asks).
    func scrolls(_ pointer: Pointer) -> Bool {
        if actsAsFinger(pointer) { return true }
        return effectiveTool == .navigate
    }

    /// How many fingers scroll: one, unless one finger takes the tool (no stylus, any tool but Navigate), then two.
    var scrollFingers: Int {
        if stylus || gestures == .kit { return 1 }
        return effectiveTool == .navigate ? 1 : 2
    }

    /// How a press of the pointer starts a selection: in Select the stylus, and one finger without a stylus, at once, and a
    /// finger beside a stylus after a long press; in no other tool (#543 2.4: the tool decides, a long press alone is no
    /// intent to select). Never where the pointer writes, never on a PDF.
    func selectStart(_ pointer: Pointer) -> SelectStart {
        guard surface == .notes, !writes(pointer) else { return .none }
        if gestures == .kit { return .touch }
        switch effectiveTool {
        case .select:
            return actsAsFinger(pointer) && stylus ? .longPress : .now
        case .navigate, .edit, .pen:
            return .none
        }
    }

    /// Whether a long press of the pointer puts the black playhead at the place under it (#543 3.1, the lead's decision 2):
    /// in Navigate, and with the Pen for a pointer that does not write (a finger beside the stylus). On the notes only.
    func holdsPlayhead(_ pointer: Pointer) -> Bool {
        guard surface == .notes, !writes(pointer) else { return false }
        return effectiveTool == .navigate || effectiveTool == .pen
    }

    /// Whether a tap of the pointer acts on the page (places the playhead, opens a note): everywhere but where it writes.
    func taps(_ pointer: Pointer) -> Bool {
        !writes(pointer)
    }

    /// Whether a press of the pointer on a playhead's handle (the black line, the cobalt knob) takes it (#511 4.1): a finger
    /// always does; the stylus only where it does not write, so with the Pen it writes over the handles as everywhere. The
    /// playheads are playback, not the selection: they move in Navigate too (#543 2.3). On the black line the page also lets
    /// the stylus in Select select, as on the roll (`page["stylus"]`, playhead-drag.ts lineTakesHead, v1.11 E-shelf-5).
    func takesPlayheads(_ pointer: Pointer) -> Bool {
        pointer == .finger || !writes(pointer)
    }

    /// Whether a press of the pointer on a selection handle takes it: only in Select, where the page alone draws them
    /// (#543 4.2).
    func takesHandles(_ pointer: Pointer) -> Bool {
        guard effectiveTool == .select else { return false }
        return takesPlayheads(pointer)
    }

    /// Whether the pen's gesture takes a touch of the pointer at a point `nearHandle` (a selection's handle) or
    /// `nearPlayhead` (a playhead's handle), within `handleReach`, or not: only a pointer that inks reaches the gesture,
    /// and it leaves the handles to the pointers that take them.
    func inkTakes(_ pointer: Pointer, nearHandle: Bool, nearPlayhead: Bool = false) -> Bool {
        inks(pointer) && !(nearHandle && takesHandles(pointer)) && !(nearPlayhead && takesPlayheads(pointer))
    }

    /// What the score page is told (`motiff.input`): for "touch" and "pen", how a press selects, whether a tap acts, whether
    /// a press on a selection handle takes it, whether a long press puts the black playhead (`hold`) and whether it colours
    /// bars (`colour`), and the colour they are coloured in (`colour`) while a pointer does; and whether the iPad is used
    /// with a stylus (`stylus`): then the stylus in Select selects on the black playhead's line, which a finger takes
    /// (v1.11, E-shelf-5; the roll's rule, Andrei's 0.7 answer 5); and whether the place's edges show their handles
    /// (`placeHandles`).
    var page: [String: Any] {
        var rules: [String: Any] = [:]
        for pointer in Pointer.allCases {
            rules[pointer.pageName] = [
                "select": selectStart(pointer).rawValue, "tap": taps(pointer), "handles": takesHandles(pointer), "hold": holdsPlayhead(pointer),
                "colour": colours(pointer),
            ] as [String: Any]
        }
        if let colour, Pointer.allCases.contains(where: colours) { rules["colour"] = colour }
        // Selection by the place of the touch (v0.6.2, #601; Select's only way since v0.6.3): the page decides by where a
        // press lands in Select, never by how long it is held (Scripts/selection/selection-places.ts).
        rules["places"] = surface == .notes
        rules["stylus"] = stylus
        rules["placeHandles"] = placeHandles
        return rules
    }

    /// How far from a selection handle's centre a touch takes the handle rather than the pen: the 44 pt target.
    static let handleReach = 22.0

    /// Whether a touch at `point` lands on one of the handles centred at `spots`, within `handleReach`: the pen's gesture
    /// and the swipes that turn the pages leave it to the handle.
    static func reaches(_ spots: [CGPoint], _ point: CGPoint) -> Bool {
        reaches(grips: spots.map { HeadGrip(top: $0, bottom: $0) }, point)
    }

    /// Whether a touch at `point` lands within `handleReach` of a playhead's handle anywhere along it: the black line from
    /// its top to its bottom, so a finger anywhere down the line drags it with the Pen on (v1.11, E-shelf-5); the knob at
    /// its centre.
    static func reaches(grips: [HeadGrip], _ point: CGPoint) -> Bool {
        grips.contains { grip in
            let along = CGVector(dx: grip.bottom.x - grip.top.x, dy: grip.bottom.y - grip.top.y)
            let length = along.dx * along.dx + along.dy * along.dy
            let share = length == 0 ? 0 : min(1, max(0, ((point.x - grip.top.x) * along.dx + (point.y - grip.top.y) * along.dy) / length))
            return hypot(point.x - grip.top.x - share * along.dx, point.y - grip.top.y - share * along.dy) <= handleReach
        }
    }
}

/// The piano roll's own two modes (#479 item 23, the approved mockup v0.5.2): Navigate, where the stylus and a finger move
/// the roll every way and a press on the notes neither selects nor edits, and Edit notes, where the roll's note editor is
/// open. Note editing lives only here, not in the bar's modes. The selection's handles and the loop strip work in both,
/// as on the score.
enum RollMode: String, CaseIterable, Sendable {
    case navigate, edit

    /// The mode the roll is in: Edit notes while the editor is open and chosen, else Navigate. Expanded (`bound` to the
    /// passage of Expand) always Navigate: Expand inspects a passage and edits no notes (#521 19.3); a draft waits for the
    /// drawer, where Edit notes comes back as it was.
    static func shown(chosen: RollMode, editorOpen: Bool, bound: Bool = false) -> RollMode {
        chosen == .edit && editorOpen && !bound ? .edit : .navigate
    }

    /// What choosing a mode does to the note editor: Edit notes opens it when it is closed; Navigate closes it when nothing
    /// was changed, and keeps a draft with changes open (its Cancel and Save stay) so that no edit is lost by a switch.
    static func choose(_ mode: RollMode, editorOpen: Bool, changed: Bool) -> (openEditor: Bool, closeEditor: Bool) {
        switch mode {
        case .edit: (!editorOpen, false)
        case .navigate: (false, editorOpen && !changed)
        }
    }
}

/// Who edits and who moves the roll (#479 item 23), by InputRules' reading of the iPad: with a stylus, the stylus edits in
/// Edit notes and a finger always moves the roll; without one, one finger edits and two move it, so every edit works with
/// a finger alone. In Navigate every pointer moves the roll, with one finger. The bar's tool decides on the roll too
/// (#543 2–4): under the modes only Select changes the selection there; the roll's own Navigate and Edit notes are about
/// editing notes.
struct RollInput: Equatable, Sendable {
    var stylus: Bool
    var mode: RollMode
    /// Whether the bar's Pen is on (#511 4.1, #521 10): then the stylus is the Pen's, which draws nothing on the roll, so
    /// there it neither selects (bar numbers, loop strip, handles), nor moves the roll, nor edits; a finger still does all.
    var penOn = false
    /// The bar's tool (RollInput.barTool).
    var tool: InputRules.Tool = .navigate

    /// The bar's tool as the roll reads it: the Pen while it is on, else the mode.
    static func barTool(mode: InteractionMode, penOn: Bool) -> InputRules.Tool {
        InputRules.Tool(mode: mode, penOn: penOn)
    }

    /// Whether a press of the pointer on the notes edits them; otherwise it moves the roll.
    func edits(_ pointer: InputRules.Pointer) -> Bool {
        guard mode == .edit, acts(pointer) else { return false }
        return stylus ? pointer == .stylus : true
    }

    /// How many fingers move the roll: two while one finger edits.
    var scrollFingers: Int {
        !stylus && mode == .edit ? 2 : 1
    }

    /// Whether a press of the pointer acts on the roll at all: not the stylus while the Pen is on (#521 10).
    func acts(_ pointer: InputRules.Pointer) -> Bool {
        pointer == .finger || !penOn
    }

    /// Whether a press of the pointer on the bar numbers, the loop strip or a handle changes the selection: only in Select
    /// (#543 2, lead decision 3); never the Pen's stylus.
    func selects(_ pointer: InputRules.Pointer) -> Bool {
        acts(pointer) && tool == .select
    }

    /// The bar's tool as the roll's page names it (roll-modes.ts, modeOf). The iPad's bar has no Edit notes (notes are
    /// edited in the roll's own mode), so that one, never chosen here, goes as Navigate.
    var pageMode: String {
        switch tool {
        case .navigate, .edit: "navigate"
        case .select: "select"
        case .pen: "pen"
        }
    }

    /// What the roll is told (`roll.input`): `penSelects` false makes the stylus do nothing there (roll-modes.ts selectsOnRoll);
    /// `mode` is the bar's tool, which decides what a press on the roll's strips and handles does (selectsOnRoll, navigatesOnRoll).
    var page: [String: Any] {
        ["touch": edits(.finger), "pen": edits(.stylus), "scrollFingers": scrollFingers, "penSelects": acts(.stylus), "mode": pageMode]
    }

    /// One tool at a time (#521 10): Edit notes on the roll and the bar's Pen are both tools that write, so choosing one puts
    /// the other away: Edit notes turns the Pen off, the Pen takes the roll back to Navigate (a draft with changes waits
    /// there for Cancel or Save, RollMode.choose).
    static func penOff(choosing mode: RollMode) -> Bool {
        mode == .edit
    }

    static func rollNavigates(penOn: Bool, mode: RollMode) -> Bool {
        penOn && mode == .edit
    }
}
