import SwiftUI

/// The lanes under the sheet of notes (behavior.ru.md, part 9; canvas IN-05 to IN-11, IN-50): the two views, the hands' colours, the
/// scale and the × in one row, and the notes falling onto the keyboard, or the two hands' rhythm in lines. The right hand is
/// `ink` and the left the lane's brass.
struct PolkaLanes: View {
    /// `falling` or `hands`.
    let shown: PolkaFallingWindow.View
    let window: PolkaFallingWindow
    @ObservedObject var roll: RollController
    let player: Player
    let text: UIText
    let moveSound: (_ bars: Int) -> Void

    var body: some View {
        VStack(spacing: 0) {
            top
            if roll.failed { PolkaLanesFailure(roll: roll, text: text) } else { lanes }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape, window.close)
        .accessibilityIdentifier("ml-lanes")
    }

    private var lanes: some View {
        let keyboard = shown == .falling
        return ScoreRollView(roll: roll)
            // What the lanes show is said by the sound's position; the hands' strip has its own words.
            .accessibilityHidden(keyboard)
            .overlay(alignment: .bottom) {
                PolkaLaneSoundElement(player: player, falling: window.falling, text: text, move: moveSound)
                    .padding(.bottom, PolkaLaneMeasure.keysLeast)
            }
            .overlay(alignment: .bottom) {
                if keyboard { PolkaLaneKeysElement(roll: roll, text: text) } else { PolkaRhythmBarsElement(roll: roll, text: text) }
            }
    }

    /// The row over the lanes: the views at the left, the × at the right and between them the hands' colours and the scale. Upright the colours
    /// go; where one row is too narrow (half the screen, a large text) the scale stands under it.
    private var top: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: PolkaSpace.sm) {
                    views
                    Spacer(minLength: 0)
                    PolkaLanesLegend(window: window, text: text)
                    Spacer(minLength: 0)
                    zoom
                    close
                }
                HStack(spacing: PolkaSpace.sm) {
                    views
                    Spacer(minLength: 0)
                    zoom
                    close
                }
                VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                    ends
                    zoom
                }
            }
            PolkaLanesInferred(window: window, text: text)
        }
        .padding(.leading, PolkaSpace.md)
        .padding(.trailing, PolkaSpace.sm)
        .padding(.top, PolkaLaneMeasure.handleRoom)
        .frame(maxWidth: .infinity, minHeight: PolkaSize.fallHeader, alignment: .topLeading)
        .polkaCatches()
    }

    private var ends: some View {
        PolkaLanesEnds(shown: shown, show: window.show, close: window.close, text: text)
    }

    private var views: some View { PolkaLanesViews(shown: shown, show: window.show, text: text).fixedSize() }

    private var close: some View { PolkaCloseButton(title: text["polkaLibrary.close"], close: window.close) }

    @ViewBuilder
    private var zoom: some View {
        // The two hands' rhythm has no buttons of its own (canvas IN-10, IN-50): two fingers change its scale.
        if !roll.failed, shown == .falling { PolkaLanesZoom(roll: roll, text: text) }
    }
}

/// The panel's two views.
private struct PolkaLanesViews: View {
    let shown: PolkaFallingWindow.View
    let show: (PolkaFallingWindow.View) -> Void
    let text: UIText

    var body: some View {
        PolkaSegments(name: text["polkaPiece.falling.view"],
                      options: [PolkaOption(value: PolkaFallingWindow.View.falling, title: text["polkaPiece.falling"]),
                                PolkaOption(value: .hands, title: text["polkaPiece.lanes.hands"])],
                      selection: Binding(get: { shown }, set: { view in
                          PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
                          show(view)
                      }))
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

/// The views and the × where they have a line of their own: in a third of the screen the views give up the room beside their words, then take a
/// second line, and the × stays whole (E-large-23).
struct PolkaLanesEnds: View {
    let shown: PolkaFallingWindow.View
    let show: (PolkaFallingWindow.View) -> Void
    let close: () -> Void
    let text: UIText

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaSpace.sm) {
                views.fixedSize()
                Spacer(minLength: 0)
                cross
            }
            HStack(spacing: PolkaSpace.sm) {
                views
                cross
            }
        }
    }

    private var views: some View { PolkaLanesViews(shown: shown, show: show, text: text) }
    private var cross: some View { PolkaCloseButton(title: text["polkaLibrary.close"], close: close) }
}

extension View {
    /// The row over the lanes, which with the panels away is clean paper to a touch.
    @MainActor func polkaLanesRow(_ panels: PolkaPanelsAway) -> some View {
        padding(.leading, PolkaSpace.xl)
            .padding(.trailing, PolkaSpace.lg)
            .padding(.vertical, PolkaSpace.xs)
            .frame(maxWidth: .infinity, minHeight: PolkaSize.zoomRow, alignment: .leading)
            .polkaCatches()
            .overlay { if panels.away { PolkaCleanPaper(touched: panels.bringBack) } }
    }
}

/// In the lanes' place when their notes could not be loaded: that it is so, and a way to try again.
struct PolkaLanesFailure: View {
    let roll: RollController
    let text: UIText

    var body: some View {
        VStack(spacing: PolkaSpace.md) {
            Text(text["polkaPiece.lanes.failed"]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                .multilineTextAlignment(.center)
            Button(text["polkaPiece.lanes.retry"]) { roll.reload() }
                .buttonStyle(PolkaButtonStyle(kind: .normal))
                .accessibilityIdentifier("ml-lanes-retry")
        }
        .padding(PolkaSpace.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The colour of each hand that plays, with its name.
private struct PolkaLanesLegend: View {
    @ObservedObject var window: PolkaFallingWindow
    let text: UIText

    var body: some View {
        HStack(spacing: PolkaLaneMeasure.handsGap) {
            ForEach(window.playing, id: \.self) { hand in
                HStack(spacing: PolkaLaneMeasure.swatchGap) {
                    RoundedRectangle(cornerRadius: PolkaLaneMeasure.swatchRadius).fill(hand == .left ? PolkaLaneMeasure.left : PolkaColor.ink)
                        .frame(width: PolkaLaneMeasure.swatchWidth, height: PolkaLaneMeasure.swatchHeight)
                    Text(text["polkaPiece.lanes.hand.\(hand.rawValue)"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(text["polkaPiece.lanes.\(hand.rawValue)"])
            }
        }
        .fixedSize()
    }
}

/// That the app worked the hands out itself, when it did.
private struct PolkaLanesInferred: View {
    @ObservedObject var window: PolkaFallingWindow
    let text: UIText

    var body: some View {
        if window.handsInferred {
            Text(text["polkaPiece.lanes.inferred"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.app)
        }
    }
}

/// The notes' names on the lanes and the lanes' scale, the bars and the octaves in view (canvas IN-05 to IN-07).
struct PolkaLanesZoom: View {
    @ObservedObject var roll: RollController
    let text: UIText
    @ObservedObject var settings = DeviceSettings.shared

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaSpace.sm) {
                names
                bars
                octaves
            }
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                HStack(spacing: PolkaSpace.sm) {
                    names
                    bars
                }
                octaves
            }
        }
        .disabled(roll.zoom == nil)
    }

    private var names: some View {
        let isOn = settings[PolkaLanesModel.namesSetting] != "off"
        return PolkaShelfIconButton(icon: .text, title: text["polkaPiece.lanes.names"], selected: isOn,
                                    size: CGSize(width: PolkaSize.touchMin, height: PolkaSize.touchMin), iconSize: PolkaLaneMeasure.namesIcon, plate: true) {
            settings.set(PolkaLanesModel.namesSetting, isOn ? "off" : "on")
        }
        .accessibilityIdentifier("ml-lanes-names")
    }

    private var bars: some View {
        count("bars", name: text["polkaPiece.zoom.bars"], roll.zoom.map { Double($0.bars) }, fewer: .timeIn, more: .timeOut)
    }

    private var octaves: some View {
        count("octaves", name: text["polkaPiece.zoom.octaves"], roll.zoom?.octaves, fewer: .keysIn, more: .keysOut, opens: shifts)
    }

    /// The keys an octave aside, for the finger as two fingers sideways do it (canvas IN-07).
    private var shifts: PolkaZoomMenu {
        func row(_ key: String, _ icon: PolkaIconName, _ step: RollZoomStep) -> PolkaZoomMenu.Row {
            .init(id: "ml-lanes-keys-\(key)", icon: icon, title: text["polkaPiece.lanes.keys.\(key)"], enabled: can(step)) { roll.step(step) }
        }
        return PolkaZoomMenu(name: text["polkaPiece.lanes.keys.shift"], rows: [row("lower", .left, .lower), row("higher", .right, .higher)])
    }

    private func count(_ key: String, name: String, _ value: Double?, fewer: RollZoomStep, more: RollZoomStep,
                       opens: PolkaZoomMenu? = nil) -> some View {
        PolkaZoomCount(amount: PolkaZoomAmount(value ?? 1, key: "polkaPiece.zoom.\(key)", text), name: name,
                       fewer: PolkaAction(title: text.format("polkaPiece.zoom.fewer", name)) { roll.step(fewer) },
                       more: PolkaAction(title: text.format("polkaPiece.zoom.more", name)) { roll.step(more) },
                       canLessen: can(fewer), canAdd: can(more), opens: opens)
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
            .frame(height: PolkaLaneMeasure.keysLeast)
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

/// How many bars of the two hands' rhythm are in view, for VoiceOver: two fingers change it, and here a swipe up or down.
private struct PolkaRhythmBarsElement: View {
    @ObservedObject var roll: RollController
    let text: UIText

    var body: some View {
        let amount = PolkaZoomAmount(Double(roll.zoom?.bars ?? 1), key: "polkaPiece.zoom.bars", text)
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: PolkaLaneMeasure.keysLeast)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(text["polkaPiece.zoom.bars"])
            .accessibilityValue("\(amount.number) \(amount.word)")
            .accessibilityAdjustableAction { roll.step($0 == .increment ? .timeOut : .timeIn) }
            .accessibilityIdentifier("ml-rhythm-bars")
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
