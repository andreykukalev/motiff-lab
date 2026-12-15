import SwiftUI
import UIKit

// What floats over the screen in the kit «Полка»: the popover and the notice.

extension View {
    /// A popover (kit rules, «Компоненты и состояния» and «Области»): sized by its content, with its tip at the control
    /// that opened it, closed by a touch outside. The system's popover gives the tip, the place, the closing and
    /// VoiceOver's modality; its content stands on `paper` with the kit's inner spacing, a popover even in a narrow window.
    func polkaPopover<Content: View>(isPresented: Binding<Bool>, arrowEdge: Edge = .top,
                                     @ViewBuilder content: @escaping () -> Content) -> some View {
        popover(isPresented: isPresented, arrowEdge: arrowEdge) {
            content()
                .padding(PolkaSpace.sm)
                .presentationBackground(PolkaColor.paper)
                .presentationCompactAdaptation(.popover)
        }
    }
}

/// A notice (kit rules, «Компоненты и состояния»; canvas B-63): a dark plate over the shelf, `ledge` with `on-ledge`
/// text, and its action («Вернуть») outlined in brass. The screen shows it for the kit's 4 s, or until it is closed
/// while VoiceOver or Switch Control runs (`shownFor`), and announces it.
struct PolkaNotice: View {
    let text: String
    var action: PolkaAction?

    var body: some View {
        HStack(spacing: PolkaSpace.md) {
            Text(text).polkaText(PolkaType.body).foregroundStyle(PolkaColor.onLedge)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let action {
                Button(action.title, action: action.perform).buttonStyle(PolkaNoticeActionStyle())
            }
        }
        .padding(.leading, PolkaSpace.lg)
        .padding(.trailing, PolkaSpace.sm)
        .padding(.vertical, PolkaSpace.xs)
        .frame(minHeight: PolkaSize.control)
        .background(PolkaColor.ledge, in: RoundedRectangle(cornerRadius: PolkaRadius.lg))
        .polkaShadow(PolkaShadow.popover)
        .accessibilityElement(children: .contain)
    }

    /// How long a notice stays: the kit's 4 s, or nil (until it is closed) while VoiceOver or Switch Control runs (kit
    /// rules, «Имена и объявления»).
    static var shownFor: TimeInterval? {
        UIAccessibility.isVoiceOverRunning || UIAccessibility.isSwitchControlRunning ? nil : PolkaMotion.toast
    }
}

/// The notice's action: brass words in a brass frame on the dark plate, 44 high.
struct PolkaNoticeActionStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PolkaStateReader(pressed: configuration.isPressed) { state in
            Self.look(state: state) { configuration.label }
        }
    }

    static func look<Label: View>(state: PolkaControlState, @ViewBuilder label: () -> Label) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.sm)
        return label()
            .polkaText(PolkaType.label)
            .foregroundStyle(PolkaColor.brass)
            .padding(.horizontal, PolkaSpace.md)
            .frame(minHeight: PolkaSize.touchMin)
            .background(state.pressed ? PolkaColor.ledge2 : Color.clear, in: shape)
            .overlay { shape.strokeBorder(PolkaColor.brass, lineWidth: PolkaMeasure.controlBorderWidth) }
            .contentShape(shape)
            .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.sm, on: .shelf)
    }
}
