import SwiftUI

/// The lanes under the place's notes (brief 4.4.9; canvas B-08): what the colours mean, what the lanes show and their
/// scale in one row, and the notes falling onto the keyboard, or the two hands' rhythm as one strip (B-42). The right hand
/// is `ink` and the left the lane's brass, named in words too, so no hand is told by colour alone. While the panels are
/// away the lanes, the keyboard and what the colours mean stay (BP-06), and a touch of that row brings the panels back.
struct PolkaLanes: View {
    @ObservedObject var rhythm: PolkaRhythmModel
    @ObservedObject var roll: RollController
    @ObservedObject var panels: PolkaPanelsAway
    let player: Player
    let text: UIText
    let moveSound: (_ bars: Int) -> Void

    var body: some View {
        VStack(spacing: 0) {
            PolkaRule(colour: PolkaColor.hair)
            top
            PolkaRule(colour: PolkaColor.hair)
            if roll.failed { failure } else { lanes }
        }
        .background(PolkaColor.paper)
        .preference(key: PolkaThemedEnds.self, value: .bottom)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-lanes")
    }

    private var lanes: some View {
        let keyboard = rhythm.lanes == .keyboard
        return ScoreRollView(roll: roll)
            // What the lanes show is said by the sound's position; the hands' strip has its own words.
            .accessibilityHidden(keyboard)
            .overlay(alignment: .bottom) {
                if keyboard {
                    PolkaLaneSoundElement(player: player, falling: rhythm.falling, text: text, move: moveSound)
                        .padding(.bottom, PolkaMeasure.keyboardHeight - PolkaSize.touchMin / 2)
                }
            }
    }

    private var failure: some View {
        VStack(spacing: PolkaSpace.md) {
            Text(text["polkaPiece.lanes.failed"]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                .multilineTextAlignment(.center)
            Button(text["polkaPiece.lanes.retry"]) { roll.retry() }
                .buttonStyle(PolkaButtonStyle(kind: .normal))
                .accessibilityIdentifier("ml-lanes-retry")
        }
        .padding(PolkaSpace.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// The row over the lanes: the colours at the left, the choice of what shows and the scale at the right; the two under
    /// each other where one row is too narrow (a large text).
    private var top: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaSpace.lg) {
                PolkaLanesLegend(rhythm: rhythm, text: text)
                Spacer(minLength: 0)
                controls
            }
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                PolkaLanesLegend(rhythm: rhythm, text: text)
                controls
            }
        }
        .padding(.horizontal, PolkaSpace.lg)
        .padding(.vertical, PolkaSpace.xs)
        .frame(maxWidth: .infinity, minHeight: PolkaMeasure.laneLegend, alignment: .leading)
        .overlay { if panels.away { PolkaCleanPaper(touched: panels.bringBack) } }
    }

    private var controls: some View {
        HStack(spacing: PolkaSpace.md) {
            PolkaDropdown(caption: text["polkaPiece.lanes.what"],
                          options: [PolkaOption(value: PolkaRhythmModel.Lanes.keyboard, title: text["polkaPiece.lanes.keyboard"]),
                                    PolkaOption(value: PolkaRhythmModel.Lanes.hands, title: text["polkaPiece.lanes.hands"])],
                          selection: Binding(get: { rhythm.lanes }, set: { rhythm.enterLanes($0) }), fitsAll: true)
                .fixedSize()
                .accessibilityIdentifier("ml-lanes-what")
            if rhythm.lanes == .keyboard, !roll.failed { PolkaLanesScaleButton(roll: roll, text: text) }
        }
        .polkaAway(panels.away)
    }
}

/// What each colour of the lanes is; under it, when the app worked the hands out itself, that it did.
private struct PolkaLanesLegend: View {
    @ObservedObject var rhythm: PolkaRhythmModel
    let text: UIText

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            HStack(spacing: PolkaSpace.md) {
                swatch(PolkaColor.ink, text["polkaPiece.lanes.right"])
                swatch(PolkaMeasure.laneLeft, text["polkaPiece.lanes.left"])
                if rhythm.lanes == .hands {
                    swatch(PolkaColor.ink, text["polkaPiece.lanes.together"], upright: true)
                    swatch(PolkaColor.textMuted, text["polkaPiece.lanes.beats"], dot: true)
                }
            }
            if rhythm.handsInferred {
                Text(text["polkaPiece.lanes.inferred"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.app)
            }
        }
    }

    /// A colour's sign and its name: a stroke of a lane, the bridge where the hands meet (`upright`) or a beat's `dot`.
    private func swatch(_ colour: Color, _ name: String, upright: Bool = false, dot: Bool = false) -> some View {
        let width = upright || dot ? PolkaSpace.xs : PolkaSpace.lg
        let height = dot ? PolkaSpace.xs : upright ? PolkaSpace.md : PolkaSpace.sm
        return HStack(spacing: PolkaSpace.xs) {
            RoundedRectangle(cornerRadius: PolkaRadius.xs).fill(colour)
                .frame(width: width, height: height)
                .accessibilityHidden(true)
            Text(name).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).fixedSize()
        }
    }
}

/// «Масштаб»: the buttons for what two fingers do on the lanes (CLAUDE.md: every gesture has a button), in a popover: how
/// many bars and octaves are in view, the keys an octave lower or higher, the whole place and the view as it opened.
private struct PolkaLanesScaleButton: View {
    @ObservedObject var roll: RollController
    let text: UIText
    @State private var open = false

    var body: some View {
        Button(text["polkaPiece.lanes.scale"]) { open.toggle() }
            .buttonStyle(PolkaButtonStyle(kind: .normal, place: .panel))
            .disabled(roll.zoom == nil)
            .accessibilityIdentifier("ml-lanes-scale")
            .polkaPopover(isPresented: $open) { PolkaLanesScale(roll: roll, text: text) }
    }
}

private struct PolkaLanesScale: View {
    @ObservedObject var roll: RollController
    let text: UIText
    @Environment(\.polkaPopoverWidth) private var room

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            steps("bars", roll.zoom?.bars, less: .timeIn, more: .timeOut)
            steps("octaves", roll.zoom?.octaves, less: .keysIn, more: .keysOut)
            HStack(spacing: PolkaSpace.sm) {
                button("lower", .lower)
                button("higher", .higher)
            }
            button("place", .place)
            button("opening", .opening)
            Text(text["polkaPiece.lanes.scale.hint"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(PolkaSpace.sm)
        .frame(width: min(PolkaSize.panelWidth, room ?? .infinity), alignment: .leading)
        .accessibilityIdentifier("ml-lanes-scale-list")
    }

    private func steps(_ key: String, _ value: Double?, less: RollZoomStep, more: RollZoomStep) -> some View {
        let words = "polkaPiece.lanes.scale.\(key)"
        return PolkaTempo(value: value.map(number) ?? "", caption: text[words], name: text[words],
                          slower: PolkaAction(title: text["\(words).less"]) { roll.step(less) },
                          faster: PolkaAction(title: text["\(words).more"]) { roll.step(more) },
                          canSlow: can(less), canSpeed: can(more), wide: true)
            .accessibilityIdentifier("ml-lanes-\(less.rawValue)")
    }

    private func button(_ key: String, _ step: RollZoomStep) -> some View {
        Button { roll.step(step) } label: {
            Text(text["polkaPiece.lanes.scale.\(key)"]).frame(maxWidth: .infinity)
        }
        .buttonStyle(PolkaButtonStyle(kind: .normal, place: .panel))
        .disabled(!can(step))
        .accessibilityIdentifier("ml-lanes-\(step.rawValue)")
    }

    private func can(_ step: RollZoomStep) -> Bool {
        roll.zoom?.can(step) ?? false
    }

    /// «2», «1,5»: whole, or with one figure after the point.
    private func number(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...1)).locale(text.locale))
    }
}

/// The line of the sound for VoiceOver (kit «Полосы на клавиатуре»): «Позиция звука», its value the place and what sounds
/// there, a swipe up or down a bar later or earlier. It alone observes the player, so the lanes' other views are not
/// built again with each position the player reports.
private struct PolkaLaneSoundElement: View {
    @ObservedObject var player: Player
    let falling: PolkaLanesModel
    let text: UIText
    let move: (_ bars: Int) -> Void
    @Environment(\.accessibilityVoiceOverEnabled) private var spoken

    var body: some View {
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: PolkaSize.touchMin)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(text["polkaPiece.lanes.sound"])
            // Worked out only for VoiceOver: the player reports about thirty times a second.
            .accessibilityValue(spoken ? falling.sounding(text) : "")
            .accessibilityHint(text["polkaPiece.sound.hint"])
            .accessibilityAdjustableAction { direction in move(direction == .increment ? 1 : -1) }
            .accessibilityIdentifier("ml-lanes-sound")
    }
}
