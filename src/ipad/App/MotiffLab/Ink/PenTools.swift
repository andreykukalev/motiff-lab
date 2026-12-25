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
    static var highlighterAlpha: CGFloat { CGFloat(PolkaFill.yellow.alpha) }
}

/// The pen on the score and on a PDF's pages: its state (one tool and each tool's settings, PenState, #495 UX-06), whether
/// the stylus writes there now, and Undo and Redo (#533 9).
@MainActor
protocol PenHolder: ObservableObject {
    var pen: PenState { get set }
    var penOn: Bool { get set }
    var canUndo: Bool { get }
    var canRedo: Bool { get }
    func undo()
    func redo()
}

extension PenHolder {
    /// What a stroke written now is, read from the one active tool and its settings.
    var tool: ScoreController.Tool { pen.stroke }
}
