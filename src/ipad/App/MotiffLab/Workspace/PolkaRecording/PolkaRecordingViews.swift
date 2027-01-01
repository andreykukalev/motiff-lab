import SwiftUI

/// «Клавиши» and «Волна» at the end of the recording's bar (kit rules, «Запись: подбор на слух», «Нижняя панель»; canvas ZV-01, ZV-30): the
/// wave alone, or the wave with the keyboard under it. The one chosen is white on the track.
struct PolkaRecordingViews: View {
    @ObservedObject var keys: RecordingSoundingKeys
    let text: UIText
    var least = PolkaRecordMeasure.view
    /// Why the keyboard cannot show (the sound not ready).
    let unavailable: String?

    var body: some View {
        HStack(spacing: 0) {
            button(.keys, "polkaRecording.view.keys", chosen: keys.shown) { keys.show(true) }
                .polkaUnavailable(unavailable)
                .accessibilityIdentifier("ml-recording-view-keys")
            button(.wave, "polkaRecording.view.wave", chosen: !keys.shown) { keys.show(false) }
                .accessibilityIdentifier("ml-recording-view-wave")
        }
        .background(PolkaColor.track, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["polkaRecording.view"])
    }

    private func button(_ icon: PolkaIconName, _ title: String, chosen: Bool, _ action: @escaping () -> Void) -> some View {
        Button {
            PolkaSpeed.untilDrawn(PolkaSpeed.tap)
            action()
        } label: {
            PolkaIcon(icon, size: PolkaRecordMeasure.iconStep)
        }
        .buttonStyle(PolkaRecordingViewStyle(least: least, chosen: chosen))
        .accessibilityLabel(text[title])
        .polkaSelected(chosen)
        .help(text[title])
    }
}

private struct PolkaRecordingViewStyle: PolkaPressable {
    let least: CGFloat
    let chosen: Bool

    func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
        PolkaSegmentStyle(chosen: chosen, inset: PolkaFormMeasure.trackInset).face(label, state)
            .frame(minWidth: least, idealWidth: PolkaRecordMeasure.view, maxWidth: PolkaRecordMeasure.view)
            .frame(height: PolkaRecordMeasure.button)
            .contentShape(Rectangle())
    }
}
