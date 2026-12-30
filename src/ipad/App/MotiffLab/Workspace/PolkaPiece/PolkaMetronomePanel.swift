import SwiftUI

/// «Метроном» (canvas B-44; brief 4.4.8), opened from the metronome's row of the place's panel, from its chip on the
/// shelf while it is on, and from «Инструменты»: under its header the tempo with its switch (PolkaMetronomeTempoRow); the
/// count before the music («Отсчёт»); «Что щёлкает», one of six (every beat, the beat in two, three or four, only the
/// first beat, only between the beats), each with a picture of its bar; and under «Отпустить метроном» «Щелчок с
/// перерывами», bars of clicks followed by bars of silence, both counted by the musician. Everything here is the
/// musician's to set: until they change it the metronome clicks every beat. The choice is the metronome's
/// (`Metronome.pattern`, kept for the piece on the device); where a pattern clicks, in sound and in the pictures alike, is
/// music-core's rule (`metronome.clicks`). No row says how the musician did (brief 7.1 rule 17).
struct PolkaMetronomePanel: View {
    /// The notes' tempo, whose bars «Отсчёт» counts by.
    let tempo: TempoSetting
    let text: UIText
    @ObservedObject private var metronome = Metronome.shared
    /// A bar of each pattern as music-core answers it, for the pictures; none until it has.
    @State private var pictures: [ClickPattern.What: ClickBar] = [:]

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            PolkaCountInCard(tempo: tempo, text: text)
            PolkaPanelHeading(title: text["polkaPiece.metronome.what"])
            VStack(spacing: PolkaSpace.xs) {
                ForEach(ClickPattern.What.allCases, id: \.self) { what in
                    PolkaClickChoice(title: text["polkaPiece.metronome.what.\(what.rawValue)"], bar: pictures[what],
                                     chosen: metronome.pattern.what == what) { metronome.edit { $0.what = what } }
                }
            }
            PolkaPanelHeading(title: text["polkaPiece.metronome.release"])
            silenceCard
        }
        .task(id: pictureBeats) { await readPictures() }
        // A container of its own, else its id takes the place of the rows' (as PolkaToolsPanel).
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-metronome-panel")
    }

    /// «Щелчок с перерывами»: the switch, and while it is on the two counts with a picture of the bars in turn.
    private var silenceCard: some View {
        let pattern = metronome.pattern
        return PolkaCard(row: true) {
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                PolkaToggle(title: text["polkaPiece.metronome.silence"], detail: text["polkaPiece.metronome.silence.note"],
                            isOn: Binding(get: { pattern.silence }, set: { on in metronome.edit { $0.silence = on } }), framed: true)
                if pattern.silence { PolkaClickSilence(text: text) }
            }
        }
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

/// The bars of clicks and of silence while the click has its breaks (B-44): their two counts and a picture of them in turn.
struct PolkaClickSilence: View {
    let text: UIText
    @ObservedObject private var metronome = Metronome.shared

    var body: some View {
        let pattern = metronome.pattern
        PolkaTempoPair {
            bars("polkaPiece.metronome.clickBars", pattern.clickBars) { $0.clickBars = $1 }
            bars("polkaPiece.metronome.silentBars", pattern.silentBars) { $0.silentBars = $1 }
        }
        PolkaClickCycle(clickBars: pattern.clickBars, silentBars: pattern.silentBars)
            .padding(.bottom, PolkaSpace.sm)
    }

    /// «щёлкает» or «молчит» over «−, число, +» for a count of bars, a step of 1, each side off at its bound; one
    /// adjustable element for VoiceOver, which has the caption in its name.
    private func bars(_ key: String, _ now: Int, set: @escaping (inout ClickPattern, Int) -> Void) -> some View {
        let name = text[key]
        return VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            Text(text["\(key).caption"]).polkaText(PolkaType.small).foregroundStyle(PolkaColor.ink).accessibilityHidden(true)
            PolkaTempo(value: String(now), caption: nil, name: name,
                       slower: PolkaAction(title: text.format("polkaPiece.metronome.less", name)) { metronome.edit { set(&$0, now - 1) } },
                       faster: PolkaAction(title: text.format("polkaPiece.metronome.more", name)) { metronome.edit { set(&$0, now + 1) } },
                       canSlow: now > ClickPattern.bars.lowerBound, canSpeed: now < ClickPattern.bars.upperBound, wide: true)
        }
    }
}

/// «− 101 + ♪ в минуту» and the metronome's switch, on `paper` between the panel's header and its body (B-44): the beats
/// are the meter's, at the speed the notes sound at, which the second line says («0.7× темпа пьесы») until the musician gives
/// the metronome a tempo of its own. While the notes play the metronome goes with them: the number is theirs, the line says
/// so («вместе с нотами, 0.7× темпа пьесы») and − and + are off (E-metro-12). The words give way to the number: they wrap, and at the accessibility sizes of text
/// they stand under the row (E-metro-11).
struct PolkaMetronomeTempoRow: View {
    let text: UIText
    @ObservedObject private var metronome = Metronome.shared
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            HStack(spacing: PolkaSpace.md) {
                tempo
                if !typeSize.isAccessibilitySize { words }
                Spacer(minLength: 0)
                PolkaSwitch(isOn: Binding(get: { metronome.running }, set: { on in
                    if on != metronome.running { metronome.toggle() }
                }), name: text["polkaPiece.metronome"], hint: nil)
                    .fixedSize()
                    .polkaSwitchFrame()
            }
            if typeSize.isAccessibilitySize { words }
        }
        .padding(.horizontal, PolkaSpace.lg)
        .padding(.vertical, PolkaSpace.sm)
        .background(PolkaColor.paper)
        .overlay(alignment: .bottom) { PolkaRule() }
    }

    /// «0.7× темпа пьесы» while the metronome follows the notes' tempo, «вместе с нотами» before it while they play.
    private var follows: String? {
        if metronome.locked { return text.format("polkaPiece.metronome.withNotes", TempoShare.text(metronome.pace)) }
        return metronome.own == nil ? text.format("polkaPiece.metronome.follows", TempoShare.text(metronome.pace)) : nil
    }

    private var tempo: some View {
        let name = text["polkaPiece.metronome.tempo"]
        return PolkaTempo(value: String(metronome.bpm), caption: nil, name: name,
                          slower: PolkaAction(title: text.format("polkaPiece.metronome.less", name)) { metronome.slower() },
                          faster: PolkaAction(title: text.format("polkaPiece.metronome.more", name)) { metronome.faster() },
                          canSlow: !metronome.locked && metronome.bpm > Metronome.minBpm,
                          canSpeed: !metronome.locked && metronome.bpm < Metronome.maxBpm, accelerates: true,
                          spoken: [text.perMinute(metronome.bpm, metronome.note), follows].compactMap { $0 }.joined(separator: ", "))
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xxs) {
            Text(PolkaTempoMark.line(text.format("polkaPiece.metronome.perMinute", metronome.note.sign), PolkaType.labelSm))
                .polkaText(PolkaType.labelSm).foregroundStyle(PolkaColor.ink)
            if let follows { Text(follows).polkaText(PolkaType.small).foregroundStyle(PolkaColor.textMuted) }
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityHidden(true)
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
struct PolkaClickDots: View {
    let levels: [Int]
    var spacing = PolkaSpace.xs

    var body: some View {
        HStack(spacing: spacing) {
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
