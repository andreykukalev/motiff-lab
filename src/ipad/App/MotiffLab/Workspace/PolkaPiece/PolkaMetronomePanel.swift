import SwiftUI

/// «Метроном» (canvas B-44; brief 4.4.8 as added on 14 December 2026, 7.9), opened from the metronome's row of the
/// place's panel, from its chip on the shelf while it is on, and from «Инструменты»: the tempo in beats a minute with
/// its switch; «Что щёлкает», one of six (every beat, the beat in two, three or four, only the first beat, only
/// between the beats), each with a picture of its bar; and «Такты тишины», bars of clicks followed by bars of silence,
/// both counted by the musician. Everything here is the musician's to set: until they change it the metronome clicks
/// every beat. The choice is the metronome's (`Metronome.pattern`, kept for the piece on the device); where a pattern
/// clicks, in sound and in the pictures alike, is music-core's rule (`metronome.clicks`). No row says how the
/// musician did (brief 7.1 rule 17). A row's footnote is folded into its (i).
struct PolkaMetronomePanel: View {
    @ObservedObject private var metronome = Metronome.shared
    let text: UIText
    /// A bar of each pattern as music-core answers it, for the pictures; none until it has.
    @State private var pictures: [ClickPattern.What: ClickBar] = [:]
    @State private var noteShown = false

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            tempoRow
            heading("polkaPiece.metronome.what")
            VStack(spacing: PolkaSpace.xs) {
                ForEach(ClickPattern.What.allCases, id: \.self) { what in
                    PolkaClickChoice(title: text["polkaPiece.metronome.what.\(what.rawValue)"], bar: pictures[what],
                                     chosen: metronome.pattern.what == what) { change { $0.what = what } }
                }
            }
            heading("polkaPiece.metronome.release")
            silenceCard
        }
        .task(id: pictureBeats) { await readPictures() }
        .accessibilityIdentifier("ml-metronome-panel")
    }

    /// «− 72 + ударов в минуту» and the metronome's switch.
    private var tempoRow: some View {
        let name = text["polkaPiece.metronome.tempo"]
        return HStack(spacing: PolkaSpace.md) {
            PolkaTempo(value: String(metronome.bpm), caption: nil, name: name,
                       slower: PolkaAction(title: text.format("polkaPiece.metronome.less", name)) { metronome.slower() },
                       faster: PolkaAction(title: text.format("polkaPiece.metronome.more", name)) { metronome.faster() },
                       canSlow: metronome.bpm > Metronome.minBpm, canSpeed: metronome.bpm < Metronome.maxBpm, accelerates: true)
                .accessibilityHint(text["polkaPiece.metronome.perMinute"])
            Text(text["polkaPiece.metronome.perMinute"]).polkaText(PolkaType.labelSm).foregroundStyle(PolkaColor.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true)
            Spacer(minLength: 0)
            PolkaSwitch(isOn: Binding(get: { metronome.running }, set: { on in
                if on != metronome.running { metronome.toggle() }
            }), name: text["polkaPiece.metronome"], hint: nil)
                .fixedSize()
                .polkaSwitchFrame()
        }
    }

    /// «Такты тишины»: the switch, and while it is on the two counts with a picture of the bars in turn.
    private var silenceCard: some View {
        let pattern = metronome.pattern
        let title = text["polkaPiece.metronome.silence"]
        let note = text["polkaPiece.metronome.silence.note"]
        return PolkaCard {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                HStack(spacing: PolkaSpace.sm) {
                    Text(title).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).accessibilityHidden(true)
                    PolkaInfoButton(detail: note, shown: $noteShown)
                    Spacer(minLength: 0)
                    PolkaSwitch(isOn: Binding(get: { pattern.silence }, set: { on in change { $0.silence = on } }),
                                name: title, hint: note)
                        .fixedSize()
                        .polkaSwitchFrame()
                }
                if noteShown { PolkaInfoText(detail: note) }
                if pattern.silence {
                    HStack(spacing: PolkaSpace.sm) {
                        bars("polkaPiece.metronome.clickBars", pattern.clickBars) { $0.clickBars = $1 }
                        bars("polkaPiece.metronome.silentBars", pattern.silentBars) { $0.silentBars = $1 }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    PolkaClickCycle(clickBars: pattern.clickBars, silentBars: pattern.silentBars)
                }
            }
        }
    }

    /// «−, число, +» for a count of bars, a step of 1, each side off at its bound; one adjustable element for VoiceOver.
    private func bars(_ key: String, _ now: Int, set: @escaping (inout ClickPattern, Int) -> Void) -> some View {
        let name = text[key]
        return PolkaTempo(value: String(now), caption: text.count("\(key).unit", now), name: name,
                          slower: PolkaAction(title: text.format("polkaPiece.metronome.less", name)) { change { set(&$0, now - 1) } },
                          faster: PolkaAction(title: text.format("polkaPiece.metronome.more", name)) { change { set(&$0, now + 1) } },
                          canSlow: now > ClickPattern.bars.lowerBound, canSpeed: now < ClickPattern.bars.upperBound, wide: true)
    }

    /// A section's name before a rule (B-44: «Что щёлкает», «Отпустить метроном»).
    private func heading(_ key: String) -> some View {
        HStack(spacing: PolkaSpace.sm) {
            Text(text[key]).polkaText(PolkaType.overline).foregroundStyle(PolkaColor.textMuted).fixedSize()
                .accessibilityAddTraits(.isHeader)
            PolkaRule()
        }
    }

    private func change(_ edit: (inout ClickPattern) -> Void) {
        var pattern = metronome.pattern
        edit(&pattern)
        metronome.change(pattern: pattern)
    }

    /// The beats of the bar the pictures show: the metronome's bar, three at most (B-44).
    private var pictureBeats: Int { min(metronome.beats, ClickPattern.pictureBeats) }

    /// A bar of each pattern from music-core, off the main thread; the panel's first frame does not wait for them.
    private func readPictures() async {
        let beats = pictureBeats
        for what in ClickPattern.What.allCases {
            let answer = await PieceCore.clickBar(facadeRequest(ClickPattern(what: what).fields(beats: beats)))
            guard !Task.isCancelled else { return }
            pictures[what] = answer.map { ClickBar($0) }
        }
    }
}

/// One of «Что щёлкает»: the kit's choice row (its circle, words and look, PolkaChoices) with a picture of its bar at its end, where there is room for it beside
/// the name (a large text, a narrow panel: the name alone). The picture is not VoiceOver's: the name says it.
private struct PolkaClickChoice: View {
    let title: String
    let bar: ClickBar?
    let chosen: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ViewThatFits(in: .horizontal) {
                row(pictured: true)
                row(pictured: false)
            }
            .padding(.horizontal, PolkaSpace.md)
            .padding(.vertical, PolkaSpace.sm)
        }
        .buttonStyle(PolkaChoiceRowStyle(chosen: chosen))
        .polkaSelected(chosen)
        .accessibilityLabel(title)
    }

    private func row(pictured: Bool) -> some View {
        HStack(spacing: PolkaSpace.md) {
            PolkaChoiceMark(chosen: chosen)
            PolkaTitleAndDetail(title: title, detail: nil).fixedSize(horizontal: pictured, vertical: !pictured)
            Spacer(minLength: 0)
            if pictured, let bar { PolkaClickDots(levels: bar.levels) }
        }
    }
}

/// A bar of a click pattern as dots, a place each (B-44): the bar's first beat the largest, a beat smaller, a part of
/// a beat the smallest, a silent place a ring.
private struct PolkaClickDots: View {
    let levels: [Int]

    var body: some View {
        HStack(spacing: PolkaSpace.xs) {
            ForEach(Array(levels.enumerated()), id: \.offset) { _, level in
                dot(ClickLevel(rawValue: level) ?? .silent)
            }
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder private func dot(_ level: ClickLevel) -> some View {
        switch level {
        case .first: Circle().fill(PolkaColor.ink).frame(width: PolkaSpace.md, height: PolkaSpace.md)
        case .beat: Circle().fill(PolkaColor.ink).frame(width: PolkaSpace.sm, height: PolkaSpace.sm)
        case .part: Circle().fill(PolkaColor.ink).frame(width: PolkaSpace.xs, height: PolkaSpace.xs)
        case .silent:
            Circle().strokeBorder(PolkaColor.controlBorder, lineWidth: PolkaMeasure.controlBorderWidth)
                .frame(width: PolkaSpace.sm, height: PolkaSpace.sm)
        }
    }
}

/// The bars of clicks and of silence in turn, twice over (B-44): a filled block for a bar that clicks, an empty one
/// for a silent bar. A picture of the two counts beside it, so it is not VoiceOver's.
private struct PolkaClickCycle: View {
    let clickBars: Int
    let silentBars: Int

    var body: some View {
        let turn = Array(repeating: true, count: clickBars) + Array(repeating: false, count: silentBars)
        HStack(spacing: PolkaSpace.xs) {
            ForEach(Array((turn + turn).enumerated()), id: \.offset) { _, clicks in
                Capsule()
                    .fill(clicks ? PolkaColor.ink : PolkaColor.paper)
                    .overlay { Capsule().strokeBorder(clicks ? PolkaColor.ink : PolkaColor.controlBorder, lineWidth: PolkaSize.lineWidth) }
                    .frame(maxWidth: .infinity)
                    .frame(height: PolkaSpace.sm)
            }
        }
        .accessibilityHidden(true)
    }
}
