import SwiftUI

/// «Звук записи» (canvas ZV-17; brief 4.13.12), opened from «•••»: with a recording that lies between the piano's keys, how far, and
/// «Подстроить», which brings it to them in one touch; the bass an octave up, for a small speaker; the pitch by semitones and by cents. A
/// change is heard at once and never touches the recording. The pitch is kept by music-core (`RecordingWorkKeeper`), whose answer gives its
/// limits; the bass on this iPad (`RecordingKeptBalance`). A piece opened read-only says that the pitch is not saved.
struct PolkaRecordingSoundPanel: View {
    @ObservedObject var settings: RecordingWorkKeeper
    @ObservedObject var shaping: RecordingShaping
    @ObservedObject var tuning: PolkaRecordingTuning
    let text: UIText

    init(session: PolkaRecordingSession) {
        settings = session.settings
        shaping = session.player.shaping
        tuning = session.tuning
        text = session.text
    }

    private static let stepper = PolkaTempoLook(number: PolkaType.tempo.sized(PolkaRecordMeasure.pitchText), width: PolkaRecordMeasure.pitchWidth)

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            if settings.readOnly { note("polkaRecording.sound.readOnly").accessibilityIdentifier("ml-sound-read-only") }
            if settings.work != nil, let off = PolkaRecordingTuning.off(tuning.measured, moved: shaping.cents) { untuned(off.cents, set: off.set) }
            PolkaCard(row: true) {
                VStack(spacing: 0) {
                    PolkaToggle(title: text["polkaRecording.sound.bassUp"], isOn: $shaping.bassUp)
                        .frame(minHeight: PolkaRecordMeasure.soundRow)
                    if let limits = settings.work?.limits {
                        PolkaRule()
                        row(text["polkaRecording.sound.semitones"], text["polkaRecording.sound.semitones.unit"], now: shaping.semitones,
                            in: limits.semitones) { .semitones($0) }
                        PolkaRule()
                        row(text["polkaRecording.sound.cents"], text["polkaRecording.sound.cents.unit"], now: shaping.cents,
                            in: limits.cents) { .cents($0) }
                    }
                }
            }
            if settings.work == nil { note("polkaRecording.sound.unread") }
        }
        .task { tuning.measure() }
    }

    /// «Запись чуть ниже инструмента, на 20 центов».
    private func untuned(_ cents: Int, set: Int) -> some View {
        PolkaCard {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: PolkaSpace.md) {
                    how(cents).fixedSize()
                    Spacer(minLength: 0)
                    tune(set)
                }
                VStack(alignment: .leading, spacing: PolkaSpace.md) {
                    how(cents)
                    tune(set)
                }
            }
        }
    }

    private func how(_ cents: Int) -> some View {
        PolkaTitleAndDetail(title: text[cents < 0 ? "polkaRecording.sound.low" : "polkaRecording.sound.high"],
                            detail: text.count("polkaRecording.sound.by", abs(cents)))
            .accessibilityElement(children: .combine)
    }

    private func tune(_ set: Int) -> some View {
        Button(text["polkaRecording.sound.tune"]) { settings.set(.cents(set)) }
            .buttonStyle(.polka(.main))
            .accessibilityIdentifier("ml-sound-tune")
    }

    /// A setting's name over its unit and «−, число, +», a step of 1, each side off at its limit; two touches of the number bring it back to
    /// the recording's own.
    private func row(_ name: String, _ unit: String, now: Int, in range: ClosedRange<Int>, change: @escaping (Int) -> RecordingSoundChange) -> some View {
        HStack(spacing: PolkaSpace.md) {
            PolkaTitleAndDetail(title: name, detail: unit).accessibilityHidden(true)
            Spacer(minLength: 0)
            PolkaTempo(value: RecordingWorkAnswer.Sound.signed(now), caption: nil, name: "\(name), \(unit)",
                       slower: PolkaAction(title: text.format("polkaRecording.sound.less", name)) { settings.set(change(now - 1)) },
                       faster: PolkaAction(title: text.format("polkaRecording.sound.more", name)) { settings.set(change(now + 1)) },
                       canSlow: now > range.lowerBound, canSpeed: now < range.upperBound, look: Self.stepper)
                .accessibilityAction(named: text["polkaRecording.sound.own"]) { settings.set(change(0)) }
                .overlay {
                    Color.clear.contentShape(Rectangle()).frame(width: PolkaRecordMeasure.pitchWidth)
                        .onTapGesture(count: 2) { settings.set(change(0)) }
                        .accessibilityHidden(true)
                }
        }
        .frame(minHeight: PolkaRecordMeasure.soundRowStep)
    }

    private func note(_ key: String) -> some View {
        Text(text[key]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// «Звук записи» in the panel's place.
struct PolkaRecordingSoundPanelHost: View {
    let session: PolkaRecordingSession
    let layout: PolkaPiecePanelLayout
    let close: () -> Void

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: session.text["polkaRecording.sound"], icon: .wave, text: session.text, close: close) {
            PolkaRecordingSoundPanel(session: session)
        }
    }
}
