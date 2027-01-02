import SwiftUI

/// The line over «Падающие ноты» a finger leads to change their height (behavior.md, 4.4.9; canvas IN-05): two touches of it, and the panel is at two
/// lines of notes again. To VoiceOver and the keyboard it is «Высота падающих нот», a step higher or lower.
struct PolkaFallHandle: View {
    @ObservedObject var height: PolkaFallHeight
    let text: UIText
    /// The finger is on it.
    @GestureState private var held = false
    @FocusState private var focused: Bool

    var body: some View {
        Capsule()
            .fill(held ? PolkaColor.ink : PolkaColor.controlBorder)
            .frame(width: held ? PolkaLaneMeasure.handleHeld : PolkaLaneMeasure.handleWidth, height: PolkaLaneMeasure.handleLine)
            .animation(.easeOut(duration: PolkaMotion.popover), value: held)
            .padding(.top, PolkaLaneMeasure.handleOver + PolkaLaneMeasure.handleTop)
            .frame(width: PolkaLaneMeasure.handleTarget, height: PolkaSize.touchMin, alignment: .top)
            .contentShape(Rectangle())
            .focusable()
            .focused($focused)
            .polkaFocusRing(focused, cornerRadius: PolkaRadius.md)
            .gesture(drag)
            .simultaneousGesture(TapGesture(count: 2).onEnded { fit() })
            .onChange(of: held) { _, held in if !held { height.letGo() } }
            .onKeyPress(.upArrow) { pressed(1) }
            .onKeyPress(.downArrow) { pressed(-1) }
            .accessibilityElement()
            .accessibilityLabel(text["polkaPiece.lanes.height"])
            .accessibilityValue(height.percent)
            .accessibilityAdjustableAction { height.step($0 == .increment ? 1 : -1) }
            .accessibilityAction(named: text["polkaPiece.lanes.height.two"], fit)
            .accessibilityIdentifier("ml-lanes-height")
            .offset(y: -PolkaLaneMeasure.handleOver)
    }

    /// By the finger's way on the screen, for the line goes with it; the way to the first 10 is no part of it, so nothing jumps.
    private var drag: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .updating($held) { _, held, _ in held = true }
            .onChanged { touch in
                let down = touch.translation.height
                if height.led || abs(down) >= PolkaMeasure.dragStart { height.lead(by: down) }
            }
    }

    private func fit() { Task { await height.fitAgain() } }

    private func pressed(_ by: Int) -> KeyPress.Result {
        height.step(by)
        return .handled
    }
}
