import SwiftUI

/// «EQ» in the recording's bar (kit rules, «Запись: подбор на слух», «Нижняя панель»; canvas ZV-16; brief 4.13.11), lit while the bass or
/// the high notes are brought out. It opens the popover with one slider between them.
struct PolkaRecordingEqualiser: View {
    @ObservedObject var shaping: RecordingShaping
    let text: UIText
    /// Its word beside its sign, where the bar has the room; else the sign alone.
    let worded: Bool
    var least: CGFloat?
    let unavailable: String?
    @Binding var isOpen: Bool

    var body: some View {
        PolkaRecordingButton(title: text["polkaRecording.eq.spoken"], width: worded ? PolkaRecordMeasure.eq : PolkaRecordMeasure.signAlone, least: least,
                             lit: shaping.tone != .asRecorded, saysLit: false, unavailable: unavailable) {
            PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
            isOpen = true
        } label: {
            PolkaIcon(.eq, size: PolkaRecordMeasure.iconLoop)
            if worded { Text(text["polkaRecording.eq"]) }
        }
        .accessibilityValue(shaping.tone.words(text))
        .accessibilityIdentifier("ml-recording-eq")
        .polkaPopover(isPresented: $isOpen, arrowEdge: .bottom) {
            PolkaRecordingBalance(shaping: shaping, text: text)
        }
    }
}

/// The slider from «Бас» to «Высокие» (canvas ZV-16): the recording's own balance in the middle, where the thumb stops near it and two
/// touches bring it back; for VoiceOver one adjustable element.
private struct PolkaRecordingBalance: View {
    @ObservedObject var shaping: RecordingShaping
    let text: UIText
    @Environment(\.polkaPopoverWidth) private var room

    private var value: Int { shaping.tone.value }

    var body: some View {
        HStack(spacing: PolkaSpace.sm) {
            side(.lowf, "polkaRecording.eq.low", leans: value < 0)
            GeometryReader { proxy in
                let run = max(proxy.size.width - PolkaSize.sliderThumb, 1)
                PolkaSliderTrack(at: run * PolkaSlider.part(of: value, in: RecordingTone.range), from: run / 2)
                    .background {
                        Capsule().fill(PolkaColor.ink).frame(width: PolkaMeasure.sliderThumbBorder, height: PolkaRecordMeasure.balanceZero)
                    }
                    .frame(maxHeight: .infinity)
                    .polkaSlides { set(Self.value(at: $0 - PolkaSize.sliderThumb / 2, of: run)) }
                    // After the touch itself, which sets the value where it is.
                    .simultaneousGesture(TapGesture(count: 2).onEnded { DispatchQueue.main.async { set(0) } })
            }
            .overlay(alignment: .bottom) {
                Text(verbatim: "0").polkaText(PolkaType.labelSm).foregroundStyle(PolkaColor.textMuted).offset(y: PolkaSpace.lg)
            }
            .frame(height: PolkaSize.touchMin)
            .padding(.bottom, PolkaSpace.md)
            side(.highf, "polkaRecording.eq.high", leans: value > 0)
        }
        .padding(.vertical, PolkaSpace.xs)
        .frame(width: min(PolkaRecordMeasure.balance - 2 * PolkaSpace.sm, room ?? .infinity))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text["polkaRecording.eq.name"])
        .accessibilityValue(shaping.tone.words(text))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: set(RecordingTone.range.stepped(from: value, by: RecordingTone.step, up: true))
            case .decrement: set(RecordingTone.range.stepped(from: value, by: RecordingTone.step, up: false))
            @unknown default: break
            }
        }
        .accessibilityAction(named: text["polkaRecording.sound.own"]) { set(0) }
    }

    private func side(_ icon: PolkaIconName, _ words: String, leans: Bool) -> some View {
        VStack(spacing: PolkaSpace.sm) {
            PolkaIcon(icon, size: PolkaRecordMeasure.iconPlay)
            Text(text[words]).polkaText(leans ? PolkaType.labelSm : PolkaType.caption).lineLimit(1).minimumScaleFactor(1 / 2)
        }
        .foregroundStyle(PolkaColor.ink)
        .frame(width: PolkaRecordMeasure.balanceSide)
    }

    private func set(_ value: Int) {
        if value != self.value { shaping.tone = RecordingTone(value) }
    }

    /// The value `x` points along a run of `run`; the middle within `tempo-snap` of it.
    static func value(at x: CGFloat, of run: CGFloat) -> Int {
        abs(x - run / 2) <= PolkaTempoMeasure.snap ? 0 : PolkaSlider.value(at: x / run, in: RecordingTone.range)
    }
}

extension RecordingTone {
    /// What stands out, for VoiceOver: «как в записи», «больше баса, 40 %».
    func words(_ text: UIText) -> String {
        guard value != 0 else { return text["polkaRecording.sound.own"] }
        return text.format(value < 0 ? "polkaRecording.eq.moreLow" : "polkaRecording.eq.moreHigh", text.percent(abs(value)))
    }
}
