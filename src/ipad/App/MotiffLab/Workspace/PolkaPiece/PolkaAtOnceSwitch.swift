import SwiftUI

/// «Стилус сразу пишет» in «•••» of the notes and of a PDF (behavior.md, 4.11.9): one row with no explanation, which leaves the menu open.
struct PolkaAtOnceSwitch: View {
    let text: UIText
    @ObservedObject private var atOnce = StylusAtOnce.shared

    var body: some View {
        PolkaRule()
        PolkaToggle(title: text["polkaPiece.pencil.atOnce"], isOn: $atOnce.on)
            .padding(.horizontal, PolkaSpace.sm)
            .accessibilityIdentifier("ml-more-at-once")
    }
}
