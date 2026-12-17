import SwiftUI

/// The tempo (kit rules, «Компоненты и состояния»; canvas B-65): «−, число, +» in a group 48 high in a `control-border`
/// frame, the number in the `tempo` style over its caption; on the shelf, or on paper as the notes' size in B-102. A −
/// or + steps on while held and is off at its bound (Andrei's answer 15 of 1.4); `accelerates`, the longer it is held
/// the faster it steps (PolkaHold; the speed's, kit rules «Скорость»). For VoiceOver the group is one adjustable element
/// named by `name` («Темп»), its value the number. With `open` the number is a button too (the shelf's speed opens its
/// popover, PolkaSpeedControl), and VoiceOver has it as the element's named action. `wide`, the group takes the width
/// it is given, its number in the middle (the steppers of «Звук записи», B-147).
struct PolkaTempo: View {
    let value: String
    let caption: String?
    let name: String
    let slower: PolkaAction
    let faster: PolkaAction
    var canSlow = true
    var canSpeed = true
    var surface: PolkaSurface = .shelf
    var open: PolkaAction?
    var wide = false
    var accelerates = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        HStack(spacing: 0) {
            step(.minus, slower, enabled: canSlow)
            if let open {
                Button(action: open.perform) { number }
                    .buttonStyle(PolkaPressStyle(surface: surface, cornerRadius: PolkaRadius.md, raised: true))
            } else {
                number
            }
            step(.plus, faster, enabled: canSpeed)
        }
        .foregroundStyle(surface.ink)
        .frame(minHeight: PolkaSize.control)
        .background(surface.raised, in: shape)
        .overlay { shape.strokeBorder(PolkaColor.controlBorder, lineWidth: PolkaMeasure.controlBorderWidth) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue(value)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: if canSpeed { faster.perform() }
            case .decrement: if canSlow { slower.perform() }
            @unknown default: break
            }
        }
        .accessibilityActions {
            if let open { Button(open.title, action: open.perform) }
        }
    }

    private var number: some View {
        VStack(spacing: PolkaSpace.xs) {
            Text(value).polkaText(PolkaType.tempo).monospacedDigit()
            if let caption {
                Text(caption).polkaText(PolkaType.small).foregroundStyle(surface.muted)
            }
        }
        .padding(.horizontal, PolkaSpace.sm)
        .frame(maxWidth: wide ? .infinity : nil, minHeight: PolkaSize.control)
    }

    @ViewBuilder
    private func step(_ icon: PolkaIconName, _ action: PolkaAction, enabled: Bool) -> some View {
        let look = PolkaPressStyle(surface: surface, cornerRadius: PolkaRadius.md, raised: true)
        let face = PolkaIcon(icon).frame(width: PolkaSize.touchMin, height: PolkaSize.control)
        Group {
            if accelerates {
                PolkaHeldStep(look: look, step: action.perform) { face }
            } else {
                Button(action: action.perform) { face }
                    .buttonStyle(look)
                    .buttonRepeatBehavior(.enabled)
            }
        }
        .disabled(!enabled)
        .accessibilityLabel(action.title)
    }
}
