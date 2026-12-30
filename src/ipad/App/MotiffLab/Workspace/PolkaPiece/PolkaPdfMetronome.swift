import SwiftUI

/// «Метроном» of a PDF (canvas PD-12, PD-13), opened by the tempo's number on its shelf. The musician sets the tempo in beats a
/// minute, or taps it, and the count, which with notes is their metre's and is not asked (`metreKnown`); what clicks and the bars of
/// silence are the notes' own (PolkaMetronomePanel), each a field with a list, and so is whether the beats are heard, seen as the
/// dots at the top, or both. All of it is the metronome's, kept for the piece on the device, the last for every piece. «Отсчёт перед
/// записью» comes with recording oneself over a PDF.
struct PolkaPdfMetronomePanel: View {
    let layout: PolkaPiecePanelLayout
    let text: UIText
    var metreKnown = false
    let close: () -> Void
    @ObservedObject private var metronome = Metronome.shared
    @ObservedObject private var choices = Metronome.shared.choices
    @State private var taps = TempoTaps()
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.metronome"], icon: .metro, row: PolkaPdfClicks(text: text),
                            text: text, close: close) {
            VStack(spacing: PolkaSpace.md) {
                if layout.side != nil || PdfViewSettings.narrow(layout.room.width) || typeSize.isAccessibilitySize {
                    tempo
                    if !metreKnown { count }
                } else {
                    HStack(spacing: PolkaSpace.md) {
                        tempo
                        if !metreKnown { count }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                clicks
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("ml-metronome-panel")
        } footer: {
            EmptyView()
        }
    }

    private var tempo: some View {
        let name = text["polkaPdf.metronome.tempo"], tap = text["polkaPdf.metronome.tap"], how = text["polkaPdf.metronome.tap.how"]
        return PolkaCard {
            VStack(spacing: PolkaSpace.sm) {
                HStack(spacing: PolkaSpace.sm) {
                    Text(name).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).accessibilityHidden(true)
                    Spacer(minLength: 0)
                    PolkaTempo(value: String(metronome.byItself), caption: nil, name: name,
                               slower: PolkaAction(title: text.format("polkaPiece.metronome.less", name)) { metronome.slower() },
                               faster: PolkaAction(title: text.format("polkaPiece.metronome.more", name)) { metronome.faster() },
                               canSlow: metronome.byItself > Metronome.minBpm, canSpeed: metronome.byItself < Metronome.maxBpm, accelerates: true)
                }
                Button {
                    if let bpm = taps.tap(at: ProcessInfo.processInfo.systemUptime) { metronome.change(bpm: bpm) }
                } label: {
                    VStack(spacing: PolkaSpace.xs) {
                        Text(tap)
                        Text(how).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                    }
                    .frame(maxWidth: .infinity, minHeight: PolkaSize.reach)
                }
                .buttonStyle(.polka(.normal, place: .panel))
                .accessibilityLabel("\(tap): \(how)")
                .accessibilityValue(String(metronome.byItself))
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
    }

    private var count: some View {
        let name = text["polkaPdf.metronome.count"]
        return PolkaCard {
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.sm) {
                    Text(name).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
                    Spacer(minLength: 0)
                    Text(text["polkaPdf.metronome.count.note"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                        .multilineTextAlignment(.trailing)
                }
                .accessibilityHidden(true)
                PolkaPresets(name: name, options: MetronomeTempo.counts.map {
                    PolkaOption(value: $0, title: String($0), spoken: text.format("polkaPdf.metronome.count.spoken", String($0)))
                }, selection: Binding(get: { metronome.beats }, set: { metronome.change(beats: $0) }))
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
    }

    /// What clicks and whether there are bars of silence, fields in the look of a window's (PD-12, the one look of a list's
    /// value), and whether the beats are heard, seen or both; the two counts of the silence in a card under them while it is on.
    @ViewBuilder private var clicks: some View {
        let pattern = metronome.pattern
        PolkaFieldColumns {
            PolkaListField(label: text["polkaPiece.metronome.what"], options: ClickPattern.What.allCases.map {
                PolkaOption(value: $0, title: text["polkaPdf.metronome.what.\($0.rawValue)"])
            }, selection: Binding(get: { pattern.what }, set: { what in metronome.edit { $0.what = what } }))
            PolkaListField(label: text["polkaPdf.metronome.silence"], options: [
                PolkaOption(value: false, title: text["polkaPdf.metronome.silence.off"]),
                PolkaOption(value: true, title: text["polkaPdf.metronome.silence.on"]),
            ], selection: Binding(get: { pattern.silence }, set: { on in metronome.edit { $0.silence = on } }))
        }
        .polkaWindowTones()
        if pattern.silence {
            PolkaCard {
                VStack(alignment: .leading, spacing: PolkaSpace.sm) { PolkaClickSilence(text: text) }
            }
        }
        PolkaListField(label: text["polkaPiece.metronome.sense"], options: ClickSense.allCases.map {
            PolkaOption(value: $0, title: text["polkaPiece.metronome.sense.\($0.rawValue)"])
        }, selection: $choices.sense)
        .polkaWindowTones()
    }
}

/// «Щёлкает», the bar's beats, the first the strongest, and the metronome's switch, under the panel's header (PD-12).
private struct PolkaPdfClicks: View {
    let text: UIText
    @ObservedObject private var metronome = Metronome.shared

    var body: some View {
        PolkaMetronomeSwitchRow(text: text) {
            Text(text["polkaPdf.metronome.clicks"]).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).accessibilityHidden(true)
            PolkaClickDots(levels: (0..<metronome.beats).map { ($0 == 0 ? ClickLevel.first : .beat).rawValue }, spacing: PolkaSpace.lg)
        }
    }
}
