import Foundation

// The playback model's scope on the score's screen; the pill's Play that shows it is PositionTransportView.swift (v2.0
// stage 0, docs/v20-kept-layer.md).

extension ScoreController {
    /// Expand's passage while it is open (#521 19, #533 2): the selection it was opened on, which plays round and round and
    /// which the playhead is kept inside; nil out of Expand.
    var expandPassage: Range<Double>? {
        PlaybackScope.expandPassage(focused: focusModel.focused, playRange: focusModel.playRange?.range)
    }

    /// Whether the playback model takes the score's selection and Цикл (T9–T11): out of Expand, whose passage loops on its
    /// own and leaves them as they are (T18).
    var holdsSelection: Bool {
        PlaybackScope.holdsSelection(focused: focusModel.focused)
    }
}

/// Where the playback model holds on the score's screen (v0.5.2; Expand since v0.6.4, spec 8), the rules apart from the
/// controller so that they are tested: one model everywhere, Expand too, which has no playback of its own; Expand holds it
/// over its passage, which always loops, and leaves the selection and Цикл of the page as they are.
enum PlaybackScope {
    /// Expand's passage while it is open: the selection it was opened on; nil out of it.
    static func expandPassage(focused: Bool, playRange: Range<Double>?) -> Range<Double>? {
        focused ? playRange : nil
    }

    /// Whether the model takes the page's selection and Цикл (T9–T11): out of Expand (T18).
    static func holdsSelection(focused: Bool) -> Bool {
        !focused
    }

    /// The model the pill's Play shows: in Expand the passage as a selection that always loops (ExpandRules.held), so its
    /// Play is the selection's, cobalt, and names where it will play from; else the player's model.
    static func shown(_ model: PlaybackModel.State, passage: Range<Double>?) -> PlaybackModel.State {
        passage.map { ExpandRules.held($0, tick: model.tick, transport: model.transport) } ?? model
    }
}
