import Combine
import CoreGraphics

/// The pen's three thicknesses in staff spaces, thin to thick, as the web app's (Scripts/score/pencil-marks.ts
/// PEN_SIZES and HIGHLIGHTER_SIZES; tests/shared/pencil-marks.test.mjs checks the two agree). The middle one is the
/// default; the highlighter is a wide translucent band.
enum PenSizes {
    static let pen: [Double] = [0.1, 0.16, 0.3]
    static let highlighter: [Double] = [1.4, 2.2, 3.2]
    static let defaultWidth = 1

    /// How much of the highlighter's colour a highlighted place shows, however many strokes cover it: the alpha of the
    /// kit's yellow fill (`color.fill.yellow`). Highlighter strokes are drawn opaque as one layer and the layer is laid on
    /// the page once at this alpha (#479 item 9: overlapping strokes showed darker blotches), live (InkInput) and on the
    /// page after.
    static var highlighterAlpha: CGFloat { PolkaStylusMeasure.markerLayer }
}

/// The pen on the score and on a PDF's pages: its state (one tool and each tool's settings, PenState, #495 UX-06), whether
/// the stylus writes there now and a finger with it, through the pencil's capsule (#1135), and Undo and Redo (#533 9).
@MainActor
protocol PenHolder: ObservableObject {
    var pen: PenState { get set }
    var penOn: Bool { get set }
    /// A drawing tool of the pencil's capsule is on, whatever the iPad lets a finger do (`InputRules.writers`).
    var fingerOn: Bool { get set }
    var canUndo: Bool { get }
    var canRedo: Bool { get }
    func undo()
    func redo()
    /// Ends once every stroke written and every change asked for so far is in music-core.
    func keepLast() async
}

extension PenHolder {
    /// What a stroke written now is, read from the one active tool and its settings.
    var tool: ScoreController.Tool { pen.stroke }

    /// What the pencil's capsule draws with; nil while none of its drawing tools is on.
    var drawing: PenState.Hand? { fingerOn ? pen.inHand : nil }

    /// The capsule's tool chosen: a finger writes, rubs out or fills with it from here, and the stylus too.
    func draw(with hand: PenState.Hand) {
        pen.take(hand)
        if !fingerOn { fingerOn = true }
    }

    /// The next movement chooses a place; a fill that waited for it instead goes, the capsule's stays for after.
    func takePlace() {
        if !fingerOn { pen.endFill() }
        pen.place()
    }

    /// The capsule's tools are put away: a finger writes no more, and the fill with it.
    func stopDrawing() {
        guard fingerOn else { return }
        fingerOn = false
        pen.endFill()
    }
}
