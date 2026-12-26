import Foundation

/// Whose a touch is on the notes and on a PDF's pages: the one place that decides it (kit «Полка»: canvas ST-01;
/// design/polka/behavior.ru.md, 4.11.9). There are no modes. Where a pointer writes (`writers`), its touches are the pen's
/// (InkInput) and the page keeps none of them, or WebKit would let the pen have none (#1381); every other pointer does what
/// a finger does: it scrolls, turns, pinches and taps by the kit's gesture table (a tap puts the sound's place, a double tap
/// or a hold chooses a bar, a drag after the hold chooses bars, an edge moves at once). The stylus writes where the notes are
/// open for writing (ScoreStylus); a finger writes nowhere yet: only the pencil's capsule will let it (#1135), and then two
/// fingers scroll.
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
    /// The colour the pen's colour bars lay ("amber", …) while they are its tool (finding 31); nil for any other tool. The
    /// pointers that write then colour through the page, as a place is chosen, instead of writing a stroke.
    var colour: String?
    /// Whether the place's edges show their handles, the rings a press takes in a touch target of their own (kit rules,
    /// «Лист на пюпитре»: only while the place's panel is open). Without them an edge is still taken at its line.
    var placeHandles = true

    /// Whether the pointer takes the pen's tool.
    func writes(_ pointer: Pointer) -> Bool {
        writers.contains(pointer)
    }

    /// Whether the pointer colours bars (finding 31): one that writes while the tool is the colour bars, on the notes.
    func colours(_ pointer: Pointer) -> Bool {
        colour != nil && surface == .notes && writes(pointer)
    }

    /// Whether the pen's own gesture (InkInput) takes the pointer: one that writes, unless it colours through the page.
    func inks(_ pointer: Pointer) -> Bool {
        writes(pointer) && !colours(pointer)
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

    /// Whether a press of the pointer on the sound's cursor or on an edge of the place takes it (#511 4.1): a finger's always;
    /// the stylus's only where it does not write, so where it does it writes over them.
    func takesHandles(_ pointer: Pointer) -> Bool {
        pointer == .finger || !writes(pointer)
    }

    /// Whether the pen's gesture takes a touch of the pointer: one that inks, unless it is `onHandle` (an edge of the place or
    /// the cursor, within `handleReach`) and the handle is the pointer's to take.
    func inkTakes(_ pointer: Pointer, onHandle: Bool) -> Bool {
        inks(pointer) && !(onHandle && takesHandles(pointer))
    }

    /// What the score page is told (`motiff.input`): for "touch" and "pen", how a press chooses a place, whether a tap acts,
    /// whether a press on the place's handles takes them and whether it colours bars (`colour`), and the colour they are
    /// coloured in while a pointer does; that a place is chosen by where a press lands (`places`); and whether the place's
    /// edges show their handles (`placeHandles`).
    var page: [String: Any] {
        var rules: [String: Any] = [:]
        for pointer in Pointer.allCases {
            rules[pointer.pageName] = [
                "select": choosesPlaces(pointer) ? "touch" : "none", "tap": taps(pointer), "handles": surface == .notes && takesHandles(pointer),
                "colour": colours(pointer),
            ] as [String: Any]
        }
        if let colour, Pointer.allCases.contains(where: colours) { rules["colour"] = colour }
        rules["places"] = surface == .notes
        rules["placeHandles"] = placeHandles
        return rules
    }

    /// How far from a handle's centre a touch takes the handle rather than the pen: the 44 pt target.
    static let handleReach = 22.0

    /// Whether a touch at `point` lands on one of the handles centred at `spots`, within `handleReach`.
    static func reaches(_ spots: [CGPoint], _ point: CGPoint) -> Bool {
        reaches(grips: spots.map { HeadGrip(top: $0, bottom: $0) }, point)
    }

    /// Whether a touch at `point` lands within `handleReach` of the cursor anywhere along it, from its top to its bottom
    /// (v1.11, E-shelf-5).
    static func reaches(grips: [HeadGrip], _ point: CGPoint) -> Bool {
        grips.contains { grip in
            let along = CGVector(dx: grip.bottom.x - grip.top.x, dy: grip.bottom.y - grip.top.y)
            let length = along.dx * along.dx + along.dy * along.dy
            let share = length == 0 ? 0 : min(1, max(0, ((point.x - grip.top.x) * along.dx + (point.y - grip.top.y) * along.dy) / length))
            return hypot(point.x - grip.top.x - share * along.dx, point.y - grip.top.y - share * along.dy) <= handleReach
        }
    }
}
