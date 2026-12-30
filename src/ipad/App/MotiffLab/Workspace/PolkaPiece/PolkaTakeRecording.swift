import SwiftUI

/// The record card of the takes' panel (O-03, B-48), of the notes and of a PDF: the button, and beside it what it records
/// (`invitation`); while a take is counted, «Идёт отсчёт», while it is recorded, «Идёт запись» and the time, and the button lets it go
/// or stops it. `waits`: why no take is made here.
struct PolkaTakeRecordCard<Invitation: View>: View {
    @ObservedObject var takes: PolkaTakes
    let waits: String?
    /// VoiceOver's name of the button before a take: «Записать себя: фраза 2».
    let spoken: String
    let text: UIText
    @ViewBuilder let invitation: Invitation

    var body: some View {
        let name = takes.counting ? text["polkaPiece.countIn.cancel"] : takes.recording ? text["polkaPiece.takes.stop"]
            : spoken
        return HStack(spacing: PolkaSpace.lg) {
            Button(action: takes.toggleRecording) {
                ZStack {
                    Circle().strokeBorder(waits == nil ? PolkaColor.ink : PolkaColor.nodata, lineWidth: PolkaMeasure.takeRecordRing)
                    if takes.recording || takes.counting {
                        RoundedRectangle(cornerRadius: PolkaRadius.xs).fill(PolkaColor.danger)
                            .frame(width: PolkaSpace.xl, height: PolkaSpace.xl)
                    } else {
                        Circle().fill(waits == nil ? PolkaColor.danger : PolkaColor.nodata)
                            .frame(width: PolkaMeasure.takeRecordDot, height: PolkaMeasure.takeRecordDot)
                    }
                }
                .frame(width: PolkaMeasure.takeRecordButton, height: PolkaMeasure.takeRecordButton)
                .background(PolkaColor.paper, in: Circle())
                .contentShape(Circle())
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaMeasure.takeRecordButton / 2))
            .polkaUnavailable(waits)
            .accessibilityLabel(name)
            .help(name)
            .accessibilityIdentifier("ml-takes-record")
            recordWords
        }
        .padding(.vertical, PolkaSpace.sm)
        .padding(.horizontal, PolkaSpace.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(PolkaTakeCard())
    }

    @ViewBuilder private var recordWords: some View {
        if let since = takes.recordingSince {
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                Text(text["polkaPiece.takes.recording"]).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
                TimelineView(.periodic(from: since, by: 1)) { moment in
                    PolkaTakeTime(since: since, now: moment.date).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                }
                .accessibilityHidden(true)
            }
        } else if let waits {
            Text(waits)
                .polkaText(PolkaType.label).foregroundStyle(PolkaColor.textMuted)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        } else if takes.counting {
            PolkaTitleAndDetail(title: text["polkaPiece.takes.counting"], detail: text["polkaPiece.takes.counting.detail"])
                .fixedSize(horizontal: false, vertical: true)
        } else {
            invitation
        }
    }
}

/// What went wrong with a take, in a line under the card, with the way on right there: «Открыть Настройки» for a microphone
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
        .padding(.horizontal, PolkaSpace.xs)
        .accessibilityIdentifier("ml-takes-problem")
    }
}

/// The lock at the takes' foot (O-03): a touch shows where the takes are kept, at an own phrase or part by its
/// number («у фразы 2»), and that the app does not rate them; VoiceOver reads the words on the lock.
struct PolkaTakesKept: View {
    let words: String
    @PolkaLeftOpen("kept") private var keptShown

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            PolkaInfoButton(detail: words, shown: $keptShown, icon: .lock)
            if keptShown { PolkaInfoText(detail: words).padding(.horizontal, PolkaSpace.xs) }
        }
        .padding(.top, PolkaSpace.md)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(words)
        .accessibilityIdentifier("ml-takes-kept")
    }
}

/// What the record card invites to: «Записать фразу 2», or while the metronome clicks «Сыграйте место под метроном» with
/// what comes first and the tempo of the click (B-48), its own though the notes play now: they stop for the take. For the eye: the button has its own words for VoiceOver, but not
/// the click's tempo, which it reads here.
struct PolkaTakeInvitation: View {
    let title: String
    @ObservedObject var tempo: TempoSetting
    let text: UIText
    @ObservedObject private var metronome = Metronome.shared
    @ObservedObject private var countIn = CountInSwitch.shared

    var body: some View {
        let mark = TempoReading.mark(metronome.note.sign, String(metronome.byItself))
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            Text(metronome.running ? text["polkaPiece.takes.withClick"] : title).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
            if metronome.running {
                Text(PolkaTempoMark.line([first, text.format("polkaPiece.takes.clickAt", mark)].compactMap { $0 }.joined(separator: " "),
                                         PolkaType.caption))
                    .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
            }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([first, text.format("polkaPiece.takes.clickAt", text.perMinute(metronome.byItself, metronome.note))]
            .compactMap { $0 }.joined(separator: " "))
        .accessibilityHidden(!metronome.running)
    }

    /// «Сначала отсчёт, потом запись.»
    private var first: String? {
        countIn.on && PolkaCountIn.unavailable(tempo.reading, text) == nil ? text["polkaPiece.takes.countFirst"] : nil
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

/// The ground of a row of the takes' panel (O-03): `paper` in a `line` frame, corners `radius.lg`.
struct PolkaTakeCard: ViewModifier {
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.lg)
        content
            .background(PolkaColor.paper, in: shape)
            .overlay { shape.strokeBorder(PolkaColor.line, lineWidth: PolkaSize.lineWidth).allowsHitTesting(false) }
    }
}
