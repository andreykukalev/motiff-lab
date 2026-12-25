import Foundation

/// Who keeps steps that can be taken back and done again: the stylus's on the notes (ScoreStylus).
@MainActor
protocol StepsKeeper: AnyObject {
    var canGoBack: Bool { get }
    var canGoForward: Bool { get }
    func back()
    func forward()
}

/// The iPad's own ways to take back and do again (three fingers swiped, its menu) for steps another type keeps: it holds none,
/// asks whether there is one, and hands the wish on. UIKit asks it on the main thread, as it asks every responder.
final class StepsUndo: UndoManager {
    /// Whose steps they are.
    weak var keeper: StepsKeeper?

    override var canUndo: Bool { MainActor.assumeIsolated { keeper?.canGoBack ?? false } }
    override var canRedo: Bool { MainActor.assumeIsolated { keeper?.canGoForward ?? false } }

    override func undo() {
        MainActor.assumeIsolated { keeper?.back() }
    }

    override func redo() {
        MainActor.assumeIsolated { keeper?.forward() }
    }
}
