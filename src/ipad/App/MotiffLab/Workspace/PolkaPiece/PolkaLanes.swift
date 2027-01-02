import SwiftUI

/// The lanes under the sheet of notes (brief 4.4.9; canvas IN-05 to IN-10): the two views, the hands' colours, the scale and the × in one
/// row, and the notes falling onto the keyboard, or the two hands' rhythm in lines. The right hand
/// is `ink` and the left the lane's brass, each with the hand's sign beside it, so no hand is told by colour alone.
struct PolkaLanes: View {
    /// `falling` or `hands`.
    let shown: PolkaFallingWindow.View
    let window: PolkaFallingWindow
    @ObservedObject var roll: RollController
    let player: Player
    /// In half the screen (canvas IN-50, IN-51) the hands are small squares and «Авто» its icon alone.
    let half: Bool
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
                if keyboard {
                    PolkaLaneSoundElement(player: player, falling: window.falling, text: text, move: moveSound)
                        .padding(.bottom, PolkaMeasure.keyboardHeight - PolkaSize.touchMin / 2)
                }
            }
            .overlay(alignment: .bottom) {
                if keyboard { PolkaLaneKeysElement(roll: roll, text: text) }
            }
    }

    /// The row over the lanes: the views at the left, the × at the right and between them the colours and the scale; those under it where one row is
    /// too narrow (half the screen, a large text), and under each other in a third of it.
    private var top: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaSpace.sm) {
                views
                legend.padding(.leading, PolkaSpace.sm)
                Spacer(minLength: 0)
                zoom
                close
            }
            VStack(spacing: PolkaSpace.xs) {
                ends
                HStack(spacing: PolkaSpace.lg) {
                    legend
                    Spacer(minLength: 0)
                    zoom
                }
            }
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                ends
                legend
                zoom
            }
        }
        .padding(.leading, PolkaSpace.md)
        .padding(.trailing, PolkaSpace.sm)
        .padding(.vertical, PolkaSpace.xs)
        .frame(maxWidth: .infinity, minHeight: PolkaSize.fallHeader, alignment: .leading)
        .polkaCatches()
    }

    private var ends: some View {
        PolkaLanesEnds(shown: shown, show: window.show, close: window.close, text: text)
    }

    private var views: some View { PolkaLanesViews(shown: shown, show: window.show, text: text).fixedSize() }

    private var close: some View { PolkaCloseButton(title: text["polkaLibrary.close"], close: window.close) }

    private var legend: some View { PolkaLanesLegend(shown: shown, window: window, half: half, text: text) }

    @ViewBuilder
    private var zoom: some View {
        if !roll.failed { PolkaLanesZoom(shown: shown, roll: roll, half: half, text: text) }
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

/// The colour of each hand that plays, or how the rhythm's lines show the hands together; under it, when the app worked
/// the hands out itself, that it did.
private struct PolkaLanesLegend: View {
    let shown: PolkaFallingWindow.View
    @ObservedObject var window: PolkaFallingWindow
    let half: Bool
    let text: UIText

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            if shown == .hands {
                HStack(spacing: PolkaSpace.sm) {
                    PolkaHandsTogether()
                    Text(text["polkaPiece.lanes.together"]).polkaText(PolkaType.tempoShare).foregroundStyle(PolkaColor.ink).fixedSize()
                }
                .accessibilityElement(children: .combine)
            } else {
                HStack(spacing: half ? PolkaSpace.sm : PolkaLaneMeasure.handsGap) {
                    ForEach(window.playing, id: \.self) { hand in
                        PolkaLaneHand(hand: hand, half: half)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(text["polkaPiece.lanes.\(hand.rawValue)"])
                    }
                }
            }
            if window.handsInferred {
                Text(text["polkaPiece.lanes.inferred"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.app)
            }
        }
    }
}

/// A hand's colour and its sign beside it; in half the screen the sign in a square of the colour.
private struct PolkaLaneHand: View {
    let hand: PlayerHands
    let half: Bool

    var body: some View {
        let colour = hand == .left ? PolkaLaneMeasure.left : PolkaColor.ink
        if half {
            sign(PolkaLaneMeasure.handIcon).foregroundStyle(PolkaColor.onInk)
                .frame(width: PolkaLaneMeasure.handSquare, height: PolkaLaneMeasure.handSquare)
                .background(colour, in: RoundedRectangle(cornerRadius: PolkaLaneMeasure.handRadius))
        } else {
            HStack(spacing: PolkaSpace.xs) {
                RoundedRectangle(cornerRadius: PolkaLaneMeasure.swatchRadius).fill(colour)
                    .frame(width: PolkaLaneMeasure.swatchWidth, height: PolkaLaneMeasure.swatchHeight)
                sign(PolkaMeasure.iconMedium).foregroundStyle(PolkaColor.ink)
            }
        }
    }

    /// The hand as the player sees their own: the left one the mirrored icon.
    private func sign(_ size: CGFloat) -> some View {
        PolkaIcon(.hand, size: size).scaleEffect(x: hand == .left ? -1 : 1)
    }
}

/// The rhythm's sign of the hands striking together: a stroke of each and the bridge between them (canvas IN-10).
private struct PolkaHandsTogether: View {
    var body: some View {
        VStack(spacing: 0) {
            stroke(PolkaColor.ink)
            Spacer(minLength: 0)
            stroke(PolkaLaneMeasure.left)
        }
        .background(alignment: .leading) {
            PolkaColor.ink.frame(width: PolkaLaneMeasure.togetherBridge)
                .padding(.vertical, PolkaLaneMeasure.togetherRow / 2)
        }
        .frame(width: PolkaLaneMeasure.swatchWidth, height: PolkaLaneMeasure.togetherHeight)
        .accessibilityHidden(true)
    }

    private func stroke(_ colour: Color) -> some View {
        RoundedRectangle(cornerRadius: PolkaLaneMeasure.togetherRadius).fill(colour).frame(height: PolkaLaneMeasure.togetherRow)
    }
}

/// The notes' names on the lanes, and the lanes' scale: «Авто», which shows the place whole, the time and the keys' width (canvas IN-05 to IN-07); of the two
/// hands' rhythm «Авто» and the bars in a row (IN-10).
struct PolkaLanesZoom: View {
    let shown: PolkaFallingWindow.View
    @ObservedObject var roll: RollController
    let half: Bool
    let text: UIText
    @ObservedObject var settings = DeviceSettings.shared

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaSpace.sm) {
                names
                auto
                bars
                octaves
            }
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                HStack(spacing: PolkaSpace.sm) {
                    names
                    auto
                    bars
                }
                octaves
            }
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                HStack(spacing: PolkaSpace.sm) {
                    names
                    auto
                }
                bars
                octaves
            }
        }
        .disabled(roll.zoom == nil)
    }

    /// The rhythm has no names.
    @ViewBuilder private var names: some View {
        if shown == .falling {
            let isOn = settings[PolkaLanesModel.namesSetting] != "off"
            PolkaNamesButton(title: text["polkaPiece.lanes.names"], isOn: isOn, half: half) {
                settings.set(PolkaLanesModel.namesSetting, isOn ? "off" : "on")
            }
            .accessibilityIdentifier("ml-lanes-names")
        }
    }

    private var auto: some View {
        PolkaAutoButton(title: text["polkaPiece.zoom.auto"], hint: text["polkaPiece.zoom.auto.hint"], isOn: roll.zoom?.auto ?? true, iconOnly: half) {
            roll.step(.auto)
        }
        .accessibilityIdentifier("ml-zoom-auto")
    }

    private var bars: some View {
        count("bars", name: text[shown == .hands ? "polkaPiece.zoom.row" : "polkaPiece.zoom.bars"], roll.zoom.map { Double($0.bars) },
              fewer: .timeIn, more: .timeOut)
    }

    /// The rhythm has no keys to show wider.
    @ViewBuilder private var octaves: some View {
        if shown == .falling {
            count("octaves", name: text["polkaPiece.zoom.octaves"], roll.zoom?.octaves, fewer: .keysIn, more: .keysOut, opens: shifts)
        }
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
