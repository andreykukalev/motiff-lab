import SwiftUI

/// «Рамка | Лассо» in the roll's head, beside its mode switch, while Select picks notes there.
struct RollPickSwitch: View {
    @ObservedObject var roll: RollController
    let text: UIText

    var body: some View {
        SegmentedChoice(options: RollPickShape.allCases.map { ($0, text[$0.label]) }, chosen: roll.pickShape, label: text["rollPick.label"]) {
            roll.pickShape = $0
        }
        .fixedSize()
        .help(text["rollPick.hint"])
    }
}

extension RollPickShape {
    /// Its word's key in the old interface.
    var label: String { "rollPick.\(rawValue)" }
}
