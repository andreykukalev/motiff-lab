import SwiftUI

/// The lanes under the place's notes (brief 4.4.9; canvas IN-05 to IN-07): what the colours mean, what the lanes show and
/// their scale in words in one row, and the notes falling onto the keyboard, or the two hands' rhythm as one strip (B-42). The right hand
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
            .overlay(alignment: .bottom) {
                if keyboard { PolkaLaneKeysElement(roll: roll, text: text) }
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

    /// The row over the lanes: the colours at the left, the choice of what shows and the scale at the right; under each
    /// other where one row is too narrow (a third of the screen, a large text).
    private var top: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaSpace.lg) {
                PolkaLanesLegend(rhythm: rhythm, text: text)
                Spacer(minLength: 0)
                what
                zoom
            }
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                PolkaLanesLegend(rhythm: rhythm, text: text)
                HStack(spacing: PolkaSpace.lg) {
                    what
                    zoom
                }
            }
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                PolkaLanesLegend(rhythm: rhythm, text: text)
                what
                zoom
            }
        }
        .padding(.leading, PolkaSpace.xl)
        .padding(.trailing, PolkaSpace.lg)
        .padding(.vertical, PolkaSpace.xs)
        .frame(maxWidth: .infinity, minHeight: PolkaSize.zoomRow, alignment: .leading)
        .polkaCatches()
        .overlay { if panels.away { PolkaCleanPaper(touched: panels.bringBack) } }
    }

    private var what: some View {
        PolkaDropdown(caption: text["polkaPiece.lanes.what"],
                      options: [PolkaOption(value: PolkaRhythmModel.Lanes.keyboard, title: text["polkaPiece.lanes.keyboard"]),
                                PolkaOption(value: PolkaRhythmModel.Lanes.hands, title: text["polkaPiece.lanes.hands"])],
                      selection: Binding(get: { rhythm.lanes }, set: { rhythm.enterLanes($0) }), fitsAll: true)
            .fixedSize()
            .accessibilityIdentifier("ml-lanes-what")
            .polkaAway(panels.away)
    }

    @ViewBuilder
    private var zoom: some View {
        if rhythm.lanes == .keyboard, !roll.failed { PolkaLanesZoom(roll: roll, text: text).polkaAway(panels.away) }
    }
}

/// What each colour of the lanes is; under it, when the app worked the hands out itself, that it did.
private struct PolkaLanesLegend: View {
    @ObservedObject var rhythm: PolkaRhythmModel
    let text: UIText

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            HStack(spacing: PolkaSpace.md) {
                named(text["polkaPiece.lanes.right"]) { hand(PolkaColor.ink) }
                named(text["polkaPiece.lanes.left"]) { hand(PolkaLaneMeasure.left) }
                if rhythm.lanes == .hands {
                    named(text["polkaPiece.lanes.together"]) { sign(PolkaColor.ink, height: PolkaSpace.md) }
                    named(text["polkaPiece.lanes.beats"]) { sign(PolkaColor.textMuted, height: PolkaSpace.xs) }
                }
            }
            if rhythm.handsInferred {
                Text(text["polkaPiece.lanes.inferred"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.app)
            }
        }
    }

    private func named<Mark: View>(_ name: String, @ViewBuilder mark: () -> Mark) -> some View {
        HStack(spacing: PolkaSpace.sm) {
            mark().accessibilityHidden(true)
            Text(name).polkaText(PolkaType.labelSm).foregroundStyle(PolkaColor.ink).fixedSize()
        }
    }

    /// A hand's sign: a small lane of its colour.
    private func hand(_ colour: Color) -> some View {
        RoundedRectangle(cornerRadius: PolkaLaneMeasure.radius).fill(colour)
            .frame(width: PolkaLaneMeasure.swatchWidth, height: PolkaLaneMeasure.swatchHeight)
    }

    /// A sign of the hands' strip: the bridge where they meet, or a beat's dot.
    private func sign(_ colour: Color, height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: PolkaRadius.xs).fill(colour).frame(width: PolkaSpace.xs, height: height)
    }
}

/// The lanes' scale in words (canvas IN-05 to IN-08): «Авто», the best view, then how many bars and octaves are in view,
/// each with a step fewer and a step more; on two lines, then on three, where one is too narrow.
struct PolkaLanesZoom: View {
    @ObservedObject var roll: RollController
    let text: UIText

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaSpace.sm) {
                auto
                bars
                octaves
            }
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                HStack(spacing: PolkaSpace.sm) {
                    auto
                    bars
                }
                octaves
            }
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                auto
                bars
                octaves
            }
        }
        .disabled(roll.zoom == nil)
    }

    private var auto: some View {
        PolkaAutoButton(title: text["polkaPiece.zoom.auto"], hint: text["polkaPiece.zoom.auto.hint"], isOn: roll.zoom?.auto ?? true) {
            roll.step(.auto)
        }
        .accessibilityIdentifier("ml-zoom-auto")
    }

    private var bars: some View {
        count("bars", roll.zoom.map { Double($0.bars) }, fewer: .timeIn, more: .timeOut)
    }

    private var octaves: some View {
        count("octaves", roll.zoom?.octaves, fewer: .keysIn, more: .keysOut)
    }

    private func count(_ key: String, _ value: Double?, fewer: RollZoomStep, more: RollZoomStep) -> some View {
        let name = text["polkaPiece.zoom.\(key)"]
        return PolkaZoomCount(amount: PolkaZoomAmount(value ?? 1, key: "polkaPiece.zoom.\(key)", text), name: name,
                              fewer: PolkaAction(title: text.format("polkaPiece.zoom.fewer", name)) { roll.step(fewer) },
                              more: PolkaAction(title: text.format("polkaPiece.zoom.more", name)) { roll.step(more) },
                              canLessen: can(fewer), canAdd: can(more))
            .accessibilityIdentifier("ml-zoom-\(key)")
    }

    private func can(_ step: RollZoomStep) -> Bool {
        roll.zoom?.can(step) ?? false
    }
}

/// The keyboard for VoiceOver: two fingers sideways move the keys shown, and here it is an action of its own.
private struct PolkaLaneKeysElement: View {
    @ObservedObject var roll: RollController
    let text: UIText

    var body: some View {
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: PolkaMeasure.keyboardHeight - PolkaSize.touchMin / 2)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(text["polkaPiece.lanes.keys"])
            .accessibilityActions {
                shift("lower", .lower)
                shift("higher", .higher)
            }
            .accessibilityIdentifier("ml-lanes-keys")
    }

    @ViewBuilder
    private func shift(_ key: String, _ step: RollZoomStep) -> some View {
        if roll.zoom?.can(step) ?? false {
            Button(text["polkaPiece.lanes.keys.\(key)"]) { roll.step(step) }
        }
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
