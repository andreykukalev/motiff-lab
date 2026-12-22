import SwiftUI

/// The tempo (kit rules, «Компоненты и состояния»; canvas B-65): «−, число, +» in a group 48 high in a `control-border`
/// frame, the number in the `tempo` style over its caption, on paper as the notes' size in B-102. A −
/// or + steps on while held and is off at its bound (Andrei's answer 15 of 1.4); `accelerates`, the longer it is held
/// the faster it steps (PolkaHold; the speed's, kit rules «Скорость»). For VoiceOver the group is one adjustable element
/// named by `name` («Темп»), its value the number. With `open` the number is a button too (the shelf's speed opens its
/// popover, PolkaSpeedControl), and VoiceOver has it as the element's named action. `wide`, the group takes the width
/// and the height it is given, its number in the middle (the steppers of «Звук записи», B-147, side by side as tall as
/// each other): its caption is never broken inside a word, so where it does not fit between − and + on one line it
/// goes under them across the whole group (the stage 2 screens check, B2: «полутонов»). `shelf`, it is the light
/// shelf's speed (kit rules, «Лист на пюпитре»: «− число +», no caption, no frame): − and + are targets of `size.reach`
/// and the number, in `speed-value`, has one width whatever it reads, so the shelf's centre never moves.
struct PolkaTempo: View {
    let value: String
    let caption: String?
    let name: String
    let slower: PolkaAction
    let faster: PolkaAction
    var canSlow = true
    var canSpeed = true
    var open: PolkaAction?
    var wide = false
    var accelerates = false
    var shelf = false
    /// What VoiceOver reads as the value where it is more than the number shown (the ramp's «75 % → 100»).
    var spoken: String?
    /// The shelf's number's one width, grown with the text size as its `speed-value` words are, so a larger text never
    /// cuts «150 %» (CLAUDE.md: Dynamic Type) and the centre still keeps one width whatever the number reads.
    @ScaledMetric(relativeTo: .body) private var valueWidth = PolkaMeasure.shelfSpeedValueWidth

    /// It stands on paper, the light shelf included.
    private var surface: PolkaSurface { .paper }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        Group {
            if wide, let caption {
                ViewThatFits(in: .horizontal) {
                    steps(caption: caption)
                    VStack(spacing: 0) {
                        steps(caption: nil)
                        Text(caption).polkaText(PolkaType.small).foregroundStyle(surface.muted)
                            .multilineTextAlignment(.center)
                            .padding([.horizontal, .bottom], PolkaSpace.sm)
                    }
                }
            } else {
                steps(caption: caption)
            }
        }
        .foregroundStyle(surface.ink)
        .frame(minHeight: height, maxHeight: wide ? .infinity : nil)
        .background(shelf ? Color.clear : surface.raised, in: shape)
        .overlay { shape.strokeBorder(shelf ? Color.clear : PolkaColor.controlBorder, lineWidth: PolkaMeasure.controlBorderWidth) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue(spoken ?? value)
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

    /// The height of − and +, and the least of the group.
    private var height: CGFloat { shelf ? PolkaSize.reach : PolkaSize.control }

    /// −, the number with `caption` under it, +.
    private func steps(caption: String?) -> some View {
        HStack(spacing: 0) {
            step(.minus, slower, enabled: canSlow)
            if let open {
                Button(action: open.perform) { number(caption: caption) }
                    .buttonStyle(PolkaPressStyle(surface: surface, cornerRadius: PolkaRadius.md, raised: true))
            } else {
                number(caption: caption)
            }
            step(.plus, faster, enabled: canSpeed)
        }
    }

    /// The number over its caption; in a wide group the caption on one line, as wide as the room between − and +
    /// (B-147), or it goes under them.
    private func number(caption: String?) -> some View {
        VStack(spacing: PolkaSpace.xs) {
            Text(value).polkaText(shelf ? PolkaType.speedValue : PolkaType.tempo).monospacedDigit()
                .lineLimit(1)
                .frame(width: shelf ? valueWidth : nil)
            if let caption {
                Text(caption).polkaText(PolkaType.small).foregroundStyle(surface.muted)
                    .lineLimit(wide ? 1 : nil)
                    .fixedSize(horizontal: wide, vertical: false)
            }
        }
        .padding(.horizontal, wide || shelf ? 0 : PolkaSpace.sm)
        .frame(maxWidth: wide ? .infinity : nil, minHeight: height)
    }

    @ViewBuilder
    private func step(_ icon: PolkaIconName, _ action: PolkaAction, enabled: Bool) -> some View {
        let look = PolkaPressStyle(surface: surface, cornerRadius: PolkaRadius.md, raised: true)
        let face = PolkaIcon(icon, size: shelf ? PolkaMeasure.iconShelf : PolkaMeasure.iconMedium)
            .frame(width: shelf ? PolkaSize.reach : PolkaSize.touchMin, height: height)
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
        .help(action.title)
        .accessibilityLabel(action.title)
    }
}
