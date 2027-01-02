import SwiftUI

/// The number of a stepper and what stands with it: how it is set and the least width it has whatever it reads, so nothing beside it
/// moves.
struct PolkaTempoLook {
    var number: PolkaTextStyle
    var caption = PolkaType.small
    /// nil: as wide as the number.
    var width: CGFloat?
    /// Between the number and its caption.
    var gap = PolkaSpace.xs
    /// Of − and +, and the least of the group.
    var height = PolkaSize.control
    /// On the shelf: − and + of the shelf's size.
    var onShelf = false
    /// Inside a white card: on a `track` with no line, − and + white under the finger.
    var inCard = false

    /// In a panel (canvas B-65, B-102).
    static let panel = PolkaTempoLook(number: PolkaType.tempo.sized(PolkaTempoMeasure.number))
    /// The notes' tempo on the shelf (NT-01): «♪ = 101» over «(0.7×)».
    static let shelf = PolkaTempoLook(number: PolkaType.tempo, caption: PolkaType.tempoShare, width: PolkaSize.shelfTempo,
                                      gap: PolkaTempoMeasure.captionGap, height: PolkaSize.reach, onShelf: true)
    /// Another number on the shelf, of the metronome (PS-09) or of a recording.
    static let shelfCount = PolkaTempoLook(number: PolkaType.speedValue.sized(PolkaShelfMeasure.speedNumber),
                                           caption: PolkaType.tempoShare.sized(PolkaShelfMeasure.countCaption),
                                           width: PolkaShelfMeasure.countWidth, height: PolkaSize.reach, onShelf: true)

    /// At the end of a row of a white card (canvas B-30).
    static let card = PolkaTempoLook(number: PolkaType.tempo.sized(PolkaTempoMeasure.cardText), width: PolkaTempoMeasure.cardNumber, inCard: true)

    /// − and +.
    fileprivate var step: CGFloat { onShelf ? PolkaSize.shelfTempoStep : inCard ? PolkaTempoMeasure.cardStep : PolkaSize.touchMin }

    /// A stepper of the tempo's window (IN-22, IN-23), its number `width` wide.
    static func window(_ width: CGFloat) -> PolkaTempoLook {
        PolkaTempoLook(number: PolkaType.tempo.sized(PolkaTempoMeasure.stepperText), width: width, height: PolkaSize.touchMin)
    }
}

/// The tempo (kit rules, «Компоненты и состояния»; canvas B-65): «−, число, +» in one white group 48 high,
/// the number over its caption, as the notes' size in B-102. A −
/// or + steps on while held and is off at its bound (Andrei's answer 15 of 1.4); `accelerates`, the longer it is held
/// the faster it steps (PolkaHold; the tempo's, kit rules «Скорость»). For VoiceOver the group is one adjustable element
/// named by `name` («Темп»), its value the number. With `open` the number is a button too (the shelf's tempo opens its
/// window), and VoiceOver has it as the element's named action. `wide`, the group takes the width
/// and the height it is given, its number in the middle (the steppers of «Звук записи», B-147, side by side as tall as
/// each other): its caption is never broken inside a word, so where it does not fit between − and + on one line it
/// goes under them across the whole group (the stage 2 screens check, B2: «полутонов»). The number is never cut in any
/// form: the group is at least as wide as it, and what stands beside the group gives way (E-metro-11). On the
/// shelf (`look`; kit rules, «Полка „Место в центре“»; canvas NT-01) − and + are `size.shelf-tempo-step` wide and
/// as high as the shelf's targets; `lit` while its window is open. `marked` is the value with a note's sign in the music face («♪ = 101»),
/// whose words for VoiceOver are the caller's.
/// `compact`, it is the number alone, which opens the window (a third of the screen); VoiceOver's element is the same,
/// adjustable as before.
struct PolkaTempo: View {
    let value: String
    let caption: String?
    var marked: AttributedString?
    /// Stands before the caption: the stopwatch of the tempo's share.
    var captionIcon: PolkaIconName?
    let name: String
    let slower: PolkaAction
    let faster: PolkaAction
    var canSlow = true
    var canSpeed = true
    var open: PolkaAction?
    var wide = false
    var accelerates = false
    var look = PolkaTempoLook.panel
    var compact = false
    var lit = false
    /// What VoiceOver reads as the value where it is more than the number shown («восьмая 101 в минуту, 0.7 от темпа пьесы»).
    var spoken: String?
    /// How much larger the text size makes the number, which its width keeps to.
    @ScaledMetric(relativeTo: .body) private var grown: CGFloat = 1

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        Group {
            if wide, let caption {
                ViewThatFits(in: .horizontal) {
                    steps(caption: caption)
                    VStack(spacing: 0) {
                        steps(caption: nil)
                        Text(caption).polkaText(PolkaType.small).foregroundStyle(PolkaColor.textMuted)
                            .multilineTextAlignment(.center)
                            .padding([.horizontal, .bottom], PolkaSpace.sm)
                    }
                }
            } else {
                steps(caption: caption)
            }
        }
        .foregroundStyle(PolkaColor.ink)
        .frame(minHeight: look.height, maxHeight: wide ? .infinity : nil)
        .polkaFace(quiet: look.inCard, in: shape)
        .background(look.inCard ? PolkaColor.track : Color.clear, in: shape)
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

    /// −, the number with `caption` under it, +.
    private func steps(caption: String?) -> some View {
        HStack(spacing: 0) {
            if !compact { step(.minus, slower, enabled: canSlow) }
            Group {
                if let open {
                    Button(action: open.perform) { number(caption: caption) }
                        .buttonStyle(PolkaTempoNumberStyle(lit: lit))
                } else {
                    number(caption: caption)
                }
            }
            // Over the number's two edges: they take no width of the kit's 42, 92 and 42.
            .overlay(alignment: .leading) { side }
            .overlay(alignment: .trailing) { side }
            if !compact { step(.plus, faster, enabled: canSpeed) }
        }
    }

    @ViewBuilder private var side: some View {
        if !compact, look.onShelf { PolkaUpright(height: look.height).allowsHitTesting(false) }
    }

    /// The number over its caption; in a wide group the caption on one line, as wide as the room between − and +
    /// (B-147), or it goes under them.
    private func number(caption: String?) -> some View {
        VStack(spacing: look.gap) {
            // As high as a line of its own face: a note's sign in the music face, whose line is higher, changes nothing.
            ZStack(alignment: .centerFirstTextBaseline) {
                Text(verbatim: "0").hidden()
                Text(marked ?? AttributedString(value)).lineLimit(1).fixedSize().frame(height: 0)
            }
            .polkaText(look.number).monospacedDigit()
            if let caption {
                HStack(spacing: PolkaSpace.xs) {
                    if let captionIcon { PolkaIcon(captionIcon, size: PolkaMeasure.iconSmall) }
                    Text(caption).polkaText(look.caption)
                        .lineLimit(wide || look.onShelf ? 1 : nil)
                        .fixedSize(horizontal: wide || look.onShelf, vertical: false)
                }
                .foregroundStyle(PolkaColor.textMuted)
            }
        }
        // In a card's row the room is the row's: in the largest text + would stand past its edge.
        .frame(minWidth: look.width.map { look.inCard ? $0 : $0 * grown })
        .padding(.horizontal, wide || look.width != nil ? 0 : PolkaSpace.sm)
        .frame(maxWidth: wide ? .infinity : nil, minHeight: look.height)
    }

    @ViewBuilder
    private func step(_ icon: PolkaIconName, _ action: PolkaAction, enabled: Bool) -> some View {
        let pressed = PolkaPressStyle(cornerRadius: PolkaRadius.md, fill: look.inCard ? PolkaColor.raised : nil)
        let face = PolkaIcon(icon, size: look.onShelf ? PolkaMeasure.iconShelf : PolkaMeasure.iconMedium)
            .frame(width: look.step, height: look.height)
        Group {
            if accelerates {
                PolkaHeldStep(look: pressed, step: action.perform) { face }
            } else {
                Button(action: action.perform) { face }
                    .buttonStyle(pressed)
                    .buttonRepeatBehavior(.enabled)
            }
        }
        .disabled(!enabled)
        .help(action.title)
        .accessibilityLabel(action.title)
    }
}

/// The number as a button: lit while the window it opens is open (IN-22), as a shelf's button that is on.
private struct PolkaTempoNumberStyle: PolkaPressable {
    let lit: Bool

    func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
        label
            .foregroundStyle(state.enabled ? PolkaColor.ink : PolkaColor.nodata)
            .polkaFace(on: lit, pressed: state.pressed, quiet: true, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
            .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.md)
    }
}

/// Two `wide` groups side by side, each half the width it is given; one under the other at the accessibility sizes of
/// text, where two numbers with their − and + are wider than a panel (E-metro-11).
struct PolkaTempoPair<Groups: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @ViewBuilder let groups: Groups

    var body: some View {
        let row = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: PolkaSpace.sm))
            : AnyLayout(HStackLayout(spacing: PolkaSpace.sm))
        row { groups }
    }
}
