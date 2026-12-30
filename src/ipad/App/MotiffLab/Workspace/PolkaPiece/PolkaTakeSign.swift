import SwiftUI

/// The sign of a take being recorded while its panel is not in view or the panels are away (canvas BP-05; kit rules, «Запись себя»): the record dot, the
/// time and «Стоп» in one capsule, the whole of which stops and keeps the take. The one control that stays with the
/// notes: while the microphone is on, that is seen. The panels are not brought back by it.
struct PolkaTakeSign: View {
    @ObservedObject var takes: PolkaTakes
    let text: UIText

    var body: some View {
        if let since = takes.recordingSince {
            TimelineView(.periodic(from: since, by: 1)) { moment in
                Button(action: takes.toggleRecording) { sign(since, at: moment.date) }
                    .buttonStyle(PolkaPressStyle(cornerRadius: PolkaMeasure.takeSign / 2))
                    .accessibilityLabel(text.format("polkaPiece.takes.sign", Self.spoken(PolkaTakeTime.seconds(since, at: moment.date), text)))
                    .accessibilityIdentifier("ml-takes-sign")
            }
        }
    }

    /// Over the notes, the pages or a window's foot, whose touch beside it is theirs.
    func overSheet() -> some View { padding(PolkaSpace.sm).polkaCatches(overNotes: true) }

    private func sign(_ since: Date, at now: Date) -> some View {
        HStack(spacing: PolkaMeasure.takeSignGap) {
            Circle().fill(PolkaColor.danger).frame(width: PolkaMeasure.takeSignDot, height: PolkaMeasure.takeSignDot)
            PolkaTakeTime(since: since, now: now).polkaText(PolkaType.tempo.sized(PolkaTempoMeasure.number)).foregroundStyle(PolkaColor.ink)
            RoundedRectangle(cornerRadius: PolkaMeasure.takeSignStopRadius).fill(PolkaColor.paper)
                .frame(width: PolkaMeasure.takeSignStop, height: PolkaMeasure.takeSignStop)
                .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                .background(PolkaColor.ink, in: Circle())
        }
        .padding(.leading, PolkaMeasure.takeSignLead)
        .padding(.trailing, PolkaSpace.sm)
        .frame(minHeight: PolkaMeasure.takeSign)
        .background(PolkaColor.paper, in: Capsule())
        .overlay { Capsule().strokeBorder(PolkaColor.controlBorder, lineWidth: PolkaMeasure.controlBorderWidth) }
        .contentShape(Capsule())
    }

    /// The time in words, as VoiceOver says it: «1 минута 5 секунд».
    nonisolated static func spoken(_ seconds: Int, _ text: UIText) -> String {
        Duration.seconds(seconds).formatted(.units(allowed: [.minutes, .seconds], width: .wide).locale(Locale(identifier: text.language)))
    }
}

/// How long the take goes on, «0:12», in digits of one width: on the panel's card and on the sign.
struct PolkaTakeTime: View {
    let since: Date
    let now: Date

    /// The whole seconds from the take's start to `now`.
    nonisolated static func seconds(_ since: Date, at now: Date) -> Int { max(Int(now.timeIntervalSince(since)), 0) }

    var body: some View {
        Text(SourceLayers.duration(Self.seconds(since, at: now) * RecordingWaveRows.second)).monospacedDigit()
    }
}
