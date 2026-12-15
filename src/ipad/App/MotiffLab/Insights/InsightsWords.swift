import Foundation

// The old interface's words for what Insights' kept types tell by a value (v2.0 stage 0, docs/v20-kept-layer.md):
// it goes with `UIText` at the cutover, and no kept type reads it.

extension TryFirst {
    /// A hint's name: «Из каких кусков» and «Сначала проще» as «Как сыграть» names its rows.
    static func title(_ hint: Hint, _ text: UIText) -> String {
        switch hint {
        case .pieces: text["howto.pieces"]
        case .simpler: text["howto.simpler"]
        default: text["self.hint.\(hint.rawValue)"]
        }
    }
}
