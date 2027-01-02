import Foundation

/// Whose a touch is on the notes and on a PDF's pages: the one place that decides it (kit «Полка»: canvas ST-01;
/// design/polka/behavior.ru.md, 4.11.9). There are no modes. Where a pointer writes (`writers`), its touches are the pen's
/// (InkInput) and the page keeps none of them, or WebKit would let the pen have none (#1381); every other pointer does what
/// a finger does: it scrolls, turns, pinches and taps by the kit's gesture table (a tap puts the sound's place, a double tap
/// or a hold chooses a bar, a drag after the hold chooses bars, an edge moves at once). The stylus points as a finger does until the
/// pencil is on, or always writes with «Стилус сразу пишет» (`StylusAtOnce`), where the notes or the pages are open for
/// writing (`SheetStylus`); a finger writes with the pencil on only where no stylus has written yet, and then two scroll (#1135). Whoever writes touches neither the sound's place nor the chosen one.
struct InputRules: Equatable, Sendable {
    enum Pointer: String, CaseIterable, Sendable {
        case finger, stylus

        /// The pointer type the page's pointer events name it by.
        var pageName: String { self == .finger ? "touch" : "pen" }
    }

    enum Surface: Sendable {
        case notes, pdf
    }

    /// The pointers that take the pen's tool now.
    var writers: Set<Pointer> = []
    var surface: Surface = .notes
    /// Whether the place's edges show their rings, which a press takes in a touch target of their own (PlaceRings decides). Without
    /// them an edge is still taken at its line.
    var placeHandles = true

    /// Whether the pointer takes the pen's tool.
    func writes(_ pointer: Pointer) -> Bool {
        writers.contains(pointer)
    }

    /// Whether the pointer scrolls the music, with as many fingers as `scrollFingers` asks: a stylus that writes never does.
    func scrolls(_ pointer: Pointer) -> Bool {
        pointer == .finger || !writes(pointer)
    }

    /// How many fingers scroll: one, or two beside a finger that writes.
    var scrollFingers: Int { writes(.finger) ? 2 : 1 }

    /// Whether a tap of the pointer acts on the page (puts the sound's place, opens a sign): everywhere but where it writes.
    func taps(_ pointer: Pointer) -> Bool {
        !writes(pointer)
    }

    /// Whether a press of the pointer chooses a place, by the kit's touch (Scripts/selection/selection-places.ts).
    func choosesPlaces(_ pointer: Pointer) -> Bool {
        surface == .notes && !writes(pointer)
    }

    /// Whether a press of the pointer on the sound's cursor or on an edge of the place takes it (#511 4.1): only where it does not
    /// write, so where it does it writes over them.
    func takesHandles(_ pointer: Pointer) -> Bool {
        !writes(pointer)
    }

    /// Who writes on a sheet that is `open` for writing (behavior.md, 4.11.9): the stylus while a tool of the pencil draws (`drawing`), or
    /// always, `atOnce`; a finger only while a tool draws and where the stylus is not what draws on this iPad (`stylusOnly`).
    static func writers(open: Bool, drawing: Bool, atOnce: Bool, stylusOnly: Bool) -> Set<Pointer> {
        guard open, drawing || atOnce else { return [] }
        return drawing && !stylusOnly ? [.stylus, .finger] : [.stylus]
    }

    /// What the score page is told (`motiff.input`): for "touch" and "pen", how a press chooses a place, whether a tap acts,
    /// whether a press on the place's handles takes them; that a place is chosen by where a press lands (`places`); and whether the place's
    /// edges show their handles (`placeHandles`).
    var page: [String: Any] {
        var rules: [String: Any] = [:]
        for pointer in Pointer.allCases {
            rules[pointer.pageName] = [
                "select": choosesPlaces(pointer) ? "touch" : "none", "tap": taps(pointer), "handles": surface == .notes && takesHandles(pointer),
            ] as [String: Any]
        }
        rules["places"] = surface == .notes
        rules["placeHandles"] = placeHandles
        return rules
    }
}
