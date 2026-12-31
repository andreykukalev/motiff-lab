import SwiftUI

/// The record button of «Записать себя» and beside it what it does (canvas TL-02), of the notes and of a PDF: what would be recorded (`title`, `detail`), the
/// beat of the count, or the time of the take; the button is «Стоп» at the same place from the count on. `waits`: why no take is made here.
struct PolkaTakeRecordRow: View {
    @ObservedObject var takes: PolkaTakes
    let waits: String?
    let title: String
    let detail: String
    /// VoiceOver's name of the button before a take: «Записать себя: фраза 2».
    let spoken: String
    let text: UIText

    private var acts: Bool { takes.run.stage != .none }

    var body: some View {
        let name = takes.counting ? text["polkaPiece.countIn.cancel"] : takes.recording ? text["polkaPiece.takes.stop"] : spoken
        let ink = waits == nil ? PolkaColor.ink : PolkaColor.nodata
        VStack(alignment: .leading, spacing: 0) {
            PolkaRule(colour: PolkaColor.hair)
            HStack(spacing: PolkaTakeMeasure.recordGap) {
                Button(action: takes.toggleRecording) {
                    ZStack {
                        Circle().strokeBorder(ink, lineWidth: PolkaTakeMeasure.recordRing)
                        if acts {
                            RoundedRectangle(cornerRadius: PolkaRadius.xs).fill(PolkaColor.danger)
                                .frame(width: PolkaTakeMeasure.recordStop, height: PolkaTakeMeasure.recordStop)
                        } else {
                            Circle().fill(waits == nil ? PolkaColor.danger : PolkaColor.nodata)
                                .frame(width: PolkaTakeMeasure.recordDot, height: PolkaTakeMeasure.recordDot)
                        }
                    }
                    .frame(width: PolkaTakeMeasure.recordButton, height: PolkaTakeMeasure.recordButton)
                    .background(PolkaColor.paper, in: Circle())
                    .contentShape(Circle())
                }
                .buttonStyle(PolkaPressStyle(cornerRadius: PolkaTakeMeasure.recordButton / 2))
                .polkaUnavailable(waits)
                .accessibilityLabel(name)
                .help(name)
                .accessibilityIdentifier("ml-takes-record")
                words
            }
            .padding(PolkaTakeMeasure.recordGap)
            .frame(maxWidth: .infinity, minHeight: PolkaTakeMeasure.recordRow, alignment: .leading)
        }
    }

    @ViewBuilder private var words: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            if acts {
                PolkaTakeTime(run: takes.run, beats: takes.run.beats, counted: "polkaPiece.takes.count", text: text)
                    .polkaText(PolkaType.tempo.sized(PolkaTakeMeasure.time)).foregroundStyle(PolkaColor.ink)
                Text(text[takes.run.stage.words(count: "polkaPiece.takes.counting.detail")]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted)
            } else if let waits {
                Text(waits).polkaText(PolkaType.label).foregroundStyle(PolkaColor.textMuted)
            } else {
                Text(title).polkaText(PolkaType.label.sized(PolkaTakeMeasure.title)).foregroundStyle(PolkaColor.ink)
                Text(detail).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
            }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}

extension TakeRun.Stage {
    /// The words' key of what a take does now, of those given.
    func words(count: String, recording: String = "polkaPiece.takes.recording", paused: String = "polkaPiece.takes.paused") -> String {
        switch self {
        case .none, .preparing, .counting: count
        case .recording: recording
        case .paused: paused
        }
    }
}

/// The time of the take on, «0:12», standing with it, in digits of one width; while it is counted, the beat (`counted`: the words' key of it, nil for the number alone).
struct PolkaTakeTime: View {
    @ObservedObject var run: TakeRun
    @ObservedObject var beats: CountInBeats
    let counted: String?
    let text: UIText

    var body: some View {
        if case .recording(let since) = run.stage {
            TimelineView(.periodic(from: since, by: 1)) { moment in time(at: moment.date) }
        } else if case .paused = run.stage {
            time(at: Date())
        } else {
            // Not VoiceOver's: the beats sound.
            Text(beat).monospacedDigit().accessibilityHidden(true)
        }
    }

    private var beat: String {
        let number = beats.shown.flatMap { shown in shown.sounding.map { String(shown.count.beats[$0].number) } } ?? "…"
        return counted.map { text.format($0, number) } ?? number
    }

    @ViewBuilder private func time(at now: Date) -> some View {
        let seconds = run.stage.seconds(at: now) ?? 0
        Text(SourceLayers.duration(seconds * RecordingWaveRows.second)).monospacedDigit()
            .accessibilityLabel(PolkaTakes.spoken(seconds, text))
    }
}

/// Under the record button: what a take begins with (`TakeSwitch`), and from the count on «Пауза», which goes on with the same take. Over a PDF nothing is counted or
/// sounds (`tempo` nil), so there is only the pause.
struct PolkaTakeChoices: View {
    @ObservedObject var takes: PolkaTakes
    let tempo: TempoSetting?
    let text: UIText

    var body: some View {
        if takes.run.stage != .none {
            PolkaTakePauseRow(takes: takes, text: text)
        } else if let tempo {
            PolkaTakeSwitches(tempo: tempo, text: text)
        }
    }
}

/// «Отсчёт перед записью» with how long the count is, two bars or one (`CountIn.bars`), dimmed where the piece's bars are not known; and «Играть со звуком».
private struct PolkaTakeSwitches: View {
    @ObservedObject var tempo: TempoSetting
    let text: UIText
    @ObservedObject private var countIn = TakeSwitch.countIn
    @ObservedObject private var withSound = TakeSwitch.withSound
    @ObservedObject private var metronome = Metronome.shared

    var body: some View {
        let why = tempo.reading?.known == false ? text["polkaPiece.countIn.noBars"] : nil
        let detail = text[CountIn.bars(of: metronome.beats) == 1 ? "polkaPiece.countIn.detail.one" : "polkaPiece.countIn.detail.two"]
        PolkaToggle(title: text["polkaPiece.countIn"], detail: why ?? detail, isOn: $countIn.on, unavailable: why, framed: true).polkaToolRow()
        PolkaToggle(title: text["polkaPiece.takes.withSound"], detail: text["polkaPiece.takes.withSound.detail"], isOn: $withSound.on, framed: true).polkaToolRow()
    }
}

/// «Пауза», pale while nothing is recorded yet, or «Продолжить» with the red dot.
private struct PolkaTakePauseRow: View {
    @ObservedObject var takes: PolkaTakes
    let text: UIText

    var body: some View {
        let waits = takes.pauseWaits(text)
        VStack(spacing: 0) {
            PolkaRule(colour: PolkaColor.hair)
            Button(action: takes.togglePause) {
                HStack(spacing: PolkaSpace.md) {
                    PolkaTakePauseSign(paused: takes.paused).frame(width: PolkaMeasure.iconLarge)
                    Text(text[takes.paused ? "polkaPiece.takes.goOn" : "polkaPiece.takes.stand"]).polkaText(PolkaType.label)
                }
                .foregroundStyle(waits == nil ? PolkaColor.ink : PolkaColor.nodata)
                .padding(.horizontal, PolkaToolMeasure.lead)
                .frame(maxWidth: .infinity, minHeight: PolkaToolMeasure.row, alignment: .leading)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: 0))
            .polkaUnavailable(waits)
            .accessibilityIdentifier("ml-takes-pause")
        }
    }
}

/// The pause, or the red dot that records on.
struct PolkaTakePauseSign: View {
    let paused: Bool

    var body: some View {
        if paused {
            Circle().fill(PolkaColor.danger).frame(width: PolkaTakeMeasure.plaqueSign, height: PolkaTakeMeasure.plaqueSign)
        } else {
            PolkaIcon(.pause, size: PolkaMeasure.iconLarge)
        }
    }
}

extension PolkaTakes {
    var paused: Bool { if case .paused = run.stage { true } else { false } }

    /// Why the take cannot stand now: nothing is recorded yet.
    func pauseWaits(_ text: UIText) -> String? { recording ? nil : text["polkaPiece.takes.counting"] }

    /// Why no take can be heard now: another is counted or recorded.
    func busy(_ text: UIText) -> String? { run.stage == .none ? nil : text[run.stage.words(count: "polkaPiece.takes.counting")] }
}

/// What went wrong with a take, in a line under the record button, with the way on right there: «Открыть Настройки» for a microphone
/// that is not allowed.
struct PolkaTakeProblem: View {
    let problem: PolkaTakes.Problem
    let text: UIText
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            Text(problem.said(text)).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                .fixedSize(horizontal: false, vertical: true)
            if problem == .denied, let settings = URL(string: UIApplication.openSettingsURLString) {
                Button(text["polkaPiece.takes.openSettings"]) { openURL(settings) }
                    .buttonStyle(.polka(.normal, place: .panel))
            }
        }
        .polkaToolRow()
        .accessibilityIdentifier("ml-takes-problem")
    }
}

extension PolkaTakes.Problem {
    /// What the musician is told of it.
    func said(_ text: UIText) -> String { text["polkaPiece.takes.problem.\(words)"] }

    /// The end of the problem's key in the words.
    private var words: String {
        switch self {
        case .denied: "denied"
        case .failed: "failed"
        case .notKept: "notKept"
        case .unreadable: "unreadable"
        }
    }
}
