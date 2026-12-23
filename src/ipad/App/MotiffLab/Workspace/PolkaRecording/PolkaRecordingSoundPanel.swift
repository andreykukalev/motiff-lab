import SwiftUI

/// «Звук записи» (canvas B-147; brief 4.13.10), opened by «Звук» on the recording's shelf: the pause between laps of
/// the segment; the pitch moved by semitones and by cents, for a recording that sounds between the piano's keys, with
/// «Сбросить» for the pitch alone (Andrei's answer 2 of 16 December). The speed is the shelf's alone, as the notes'
/// (PolkaSpeedControl; brief 7.26: no steps of 1 %, so B-147's stepper and presets left the panel; question 4 to
/// Andrei). A change is heard at once and kept by music-core (`RecordingWorkKeeper`), whose answer gives every limit
/// here. The numbers shown are the player's, what is heard now. A piece opened read-only says that nothing of this is
/// saved. What explains a group (the pause between laps, the pitch) is its heading's footnote, folded into an (i) (kit
/// rules, «Весь холст в виде «Лист на пюпитре»», 21.12): a touch shows it under the heading, VoiceOver reads it as the
/// heading's hint.
struct PolkaRecordingSoundPanel: View {
    @ObservedObject var settings: RecordingWorkKeeper
    @ObservedObject var player: RecordingPlayer
    let text: UIText
    /// The headings whose footnote is shown, by their words' key.
    @State private var notesShown: Set<String> = []

    init(session: PolkaRecordingSession) {
        settings = session.settings
        player = session.player
        text = session.text
    }

    var body: some View {
        if let limits = settings.work?.limits {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                if settings.readOnly { note("polkaRecording.sound.readOnly").accessibilityIdentifier("ml-sound-read-only") }
                heading("polkaRecording.sound.pause", note: "polkaRecording.sound.pause.note")
                PolkaSegments(name: text["polkaRecording.sound.pause"], options: limits.pauses.map { PolkaOption(value: $0, title: pause($0)) },
                              selection: Binding(get: { player.lapPause }, set: { settings.set(.pause($0)) }))
                heading("polkaRecording.sound.pitch", note: "polkaRecording.sound.pitch.note")
                pitch(limits)
                Button(text["polkaRecording.sound.resetPitch"]) { settings.reset(pitchOnly: true) }
                    .buttonStyle(.polka(.normal, place: .panel))
                    .polkaUnavailable(player.semitones == 0 && player.cents == 0 ? text["polkaRecording.sound.pitchIsOwn"] : nil)
                    .accessibilityLabel(text["polkaRecording.sound.resetPitch.spoken"])
                    .accessibilityInputLabels([text["polkaRecording.sound.resetPitch"]])
            }
        } else {
            note("polkaRecording.sound.unread")
        }
    }

    /// The two steppers of the pitch side by side, each half the panel's width (B-147; PolkaTempoPair), each number over its unit in
    /// the form the number takes («полутон», «полутона», «полутонов»), as tall as each other however their units fit.
    private func pitch(_ limits: RecordingWorkAnswer.Limits) -> some View {
        PolkaTempoPair {
            stepper(name: text["polkaRecording.sound.semitones"], value: RecordingWorkAnswer.Sound.signed(player.semitones),
                    caption: text.count("polkaRecording.sound.semitones.unit", abs(player.semitones)),
                    now: player.semitones, in: limits.semitones) { .semitones($0) }
            stepper(name: text["polkaRecording.sound.cents"], value: RecordingWorkAnswer.Sound.signed(player.cents),
                    caption: text.count("polkaRecording.sound.cents.unit", abs(player.cents)),
                    now: player.cents, in: limits.cents) { .cents($0) }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    /// A section's name before a rule (B-147: «Пауза между повторами», «Высота») with the (i) of its footnote at the
    /// rule's end, the footnote under them while it is shown.
    private func heading(_ key: String, note: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: PolkaSpace.sm) {
                Text(text[key]).polkaText(PolkaType.overline).foregroundStyle(PolkaColor.textMuted).fixedSize()
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityHint(text[note])
                PolkaRule()
                PolkaInfoButton(detail: text[note], shown: Binding(get: { notesShown.contains(key) }, set: { shown in
                    if shown { notesShown.insert(key) } else { notesShown.remove(key) }
                }))
            }
            if notesShown.contains(key) { PolkaInfoText(detail: text[note]) }
        }
    }

    private func note(_ key: String) -> some View {
        Text(text[key]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// «−, число, +» for one setting, a step of 1, each side off at its limit; VoiceOver has it as one adjustable
    /// element (PolkaTempo).
    private func stepper(name: String, value: String, caption: String, now: Int, in range: ClosedRange<Int>,
                         change: @escaping (Int) -> RecordingSoundChange) -> some View {
        PolkaTempo(value: value, caption: caption, name: name,
                   slower: PolkaAction(title: text.format("polkaRecording.sound.less", name)) { settings.set(change(now - 1)) },
                   faster: PolkaAction(title: text.format("polkaRecording.sound.more", name)) { settings.set(change(now + 1)) },
                   canSlow: now > range.lowerBound, canSpeed: now < range.upperBound, wide: true)
    }

    /// A pause in words: «нет», «2 с».
    private func pause(_ milliseconds: Int) -> String {
        milliseconds == 0 ? text["polkaRecording.sound.pause.none"]
            : text.format("polkaRecording.sound.pause.seconds", String(RecordingWorkAnswer.Limits.seconds(of: milliseconds)))
    }
}

/// «Звук записи» in the panel's place: its icon, the row of the segment it is heard on while there is a whole one
/// (B-147: «отрезок 0:12–0:26»; no «о записи», kit rules of 21.12), and at its foot «Вернуть как в записи», off while the sound is the
/// recording's own.
struct PolkaRecordingSoundPanelHost: View {
    @ObservedObject var session: PolkaRecordingSession
    let layout: PolkaPiecePanelLayout
    let close: () -> Void
    let resize: (PolkaPanelHeight) -> Void

    var body: some View {
        let text = session.text
        let place = session.wholeSegment.map { segment in
            PolkaPanelPlace(name: text.format("polkaRecording.sound.segment", session.span(from: segment.lowerBound, to: segment.upperBound)),
                            handwritten: false, bars: "")
        }
        PolkaPiecePanelHost(layout: layout, title: text["polkaRecording.sound"], icon: .wave, place: place, text: text,
                            close: close, resize: resize) {
            PolkaRecordingSoundPanel(session: session)
        } footer: {
            Button {
                session.settings.reset(pitchOnly: false)
            } label: {
                Text(text["polkaRecording.sound.asRecorded"]).frame(maxWidth: .infinity)
            }
            .buttonStyle(.polka(.normal))
            .polkaUnavailable(session.settings.work?.sound.asRecorded == false ? nil : text["polkaRecording.sound.isAsRecorded"])
            .accessibilityIdentifier("ml-sound-as-recorded")
            .padding(.horizontal, PolkaSpace.lg)
            .padding(.vertical, PolkaSpace.md)
            .background(PolkaColor.paper)
            .overlay(alignment: .top) { PolkaRule() }
        }
    }
}
