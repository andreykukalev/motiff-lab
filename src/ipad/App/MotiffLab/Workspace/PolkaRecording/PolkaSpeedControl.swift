import SwiftUI

/// The speed in the recording's bar (kit rules, «Запись: подбор на слух»; canvas ZV-01, ZV-05, ZV-37): «0.75×», lit while it is not the
/// recording's own, with its sign where it is `record-speed` wide. It opens the five speeds; one touched is the speed at once and closes
/// them. A speed kept before there were five plays as it is and shows on the button. VoiceOver goes through the five by its swipes. The
/// speed is the caller's, read and written through `percent` (`RecordingWorkKeeper`).
struct PolkaSpeedControl: View {
    let percent: Binding<Int>
    let text: UIText
    /// The speeds music-core takes.
    let range: ClosedRange<Int>
    let width: CGFloat
    /// Why the speed cannot change now (the sound not ready).
    let unavailable: String?
    /// Whether the speeds are open, kept by the caller, where the button changes its place in the view as the iPad turns, so they
    /// stay open (E-speed-4).
    @Binding var isOpen: Bool

    private var choices: [Int] { RecordingSpeed.choices.filter(range.contains) }

    var body: some View {
        let now = percent.wrappedValue
        PolkaRecordingButton(title: text["polkaPiece.speed"], width: width, lit: now != RecordingSpeed.own, saysLit: false,
                             unavailable: unavailable, action: show) {
            if width >= PolkaRecordMeasure.speed { PolkaIcon(.speed, size: PolkaRecordMeasure.iconLoop) }
            Text(Self.times(now))
        }
        .accessibilityValue(text.percent(now))
        .accessibilityAdjustableAction { step(up: $0 == .increment) }
        .accessibilityIdentifier("ml-recording-speed")
        .polkaPopover(isPresented: $isOpen, arrowEdge: .bottom) {
            HStack(spacing: 0) {
                ForEach(choices, id: \.self) { choice($0, chosen: $0 == now) }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(text["polkaPiece.speed"])
        }
    }

    private func choice(_ value: Int, chosen: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRecordMeasure.speedChoiceRadius)
        return Button {
            percent.wrappedValue = value
            isOpen = false
        } label: {
            Text(Self.times(value)).polkaText(PolkaType.label.sized(PolkaRecordMeasure.word)).monospacedDigit().lineLimit(1)
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .frame(minWidth: PolkaSize.touchMin, idealWidth: PolkaRecordMeasure.speedChoiceWidth, maxWidth: PolkaRecordMeasure.speedChoiceWidth)
                .frame(height: PolkaRecordMeasure.speedChoiceHeight)
                .background(chosen ? PolkaColor.band : Color.clear, in: shape)
                .overlay { if chosen { shape.strokeBorder(PolkaColor.edge, lineWidth: PolkaMeasure.placeEdge) } }
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRecordMeasure.speedChoiceRadius))
        .accessibilityLabel(text.percent(value))
        .polkaSelected(chosen)
        .accessibilityIdentifier("ml-speed-\(value)")
    }

    /// The next of the five faster or slower; none past the last.
    private func step(up: Bool) {
        let now = percent.wrappedValue
        if let next = up ? choices.first(where: { $0 > now }) : choices.last(where: { $0 < now }) { percent.wrappedValue = next }
    }

    private func show() {
        PolkaSpeed.untilDrawn(PolkaSpeed.speedPopoverFirstFrame)
        isOpen = true
    }

    /// «0.75×».
    private static func times(_ percent: Int) -> String { TempoShare.text(TempoShare.share(percent)) + "×" }
}

extension UIText {
    /// A recording's speed or a PDF page's size in percent, «70 %».
    func percent(_ value: Int) -> String {
        format("polkaPiece.percent", String(value))
    }

    /// Beats a minute in words, for VoiceOver, which reads no note signs: «101 восьмых в минуту».
    func perMinute(_ beats: Int, _ note: CountedNote) -> String {
        format("polkaPiece.speed.heard", String(beats), self["polkaPiece.note.\(note.name)"])
    }
}
