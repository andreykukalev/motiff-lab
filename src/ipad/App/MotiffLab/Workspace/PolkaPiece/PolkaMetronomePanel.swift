import SwiftUI

/// «Метроном» (canvas IN-27, B-44; brief 4.4.8), opened from the metronome's «^» on the shelf: under its
/// header its switch (PolkaMetronomeWith); «Когда щёлкает», the count, the music or both; «Темп» (PolkaMetronomeTempo);
/// «Что щёлкает», one of six (every beat, the beat in two, three or four, only the first beat, only between the beats), each
/// with a picture of its bar; under «Отпустить метроном» «Щелчок с перерывами», bars of clicks followed by bars of silence,
/// both counted by the musician; and whether its beats are heard, seen as the dots at the top, or both. Everything here is the
/// musician's to set: until they change it the metronome counts, clicks every beat and shows its dots. What clicks is kept for
/// the piece on the device, when and how for every piece (`Metronome.choices`); where a pattern clicks, in sound and in the
/// pictures alike, is music-core's rule (`metronome.clicks`). No row says how the musician did (brief 7.1 rule 17).
struct PolkaMetronomePanel: View {
    let text: UIText
    @ObservedObject private var metronome = Metronome.shared
    @ObservedObject private var choices = Metronome.shared.choices
    /// A bar of each pattern as music-core answers it, for the pictures; none until it has.
    @State private var pictures: [ClickPattern.What: ClickBar] = [:]

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            PolkaPanelHeading(title: text["polkaPiece.metronome.when"])
            PolkaClickCard(options: ClickWhen.allCases) { when in
                PolkaClickChoice(title: text["polkaPiece.metronome.when.\(when.rawValue)"], chosen: choices.when == when) {
                    choices.when = when
                } picture: { _ in
                    PolkaClickWhenPicture(when: when)
                }
            }
            PolkaPanelHeading(title: text["polkaPiece.metronome.tempos"])
            PolkaMetronomeTempo(text: text)
            PolkaPanelHeading(title: text["polkaPiece.metronome.what"])
            PolkaClickCard(options: ClickPattern.What.allCases) { what in
                PolkaClickChoice(title: text["polkaPiece.metronome.what.\(what.rawValue)"], chosen: metronome.pattern.what == what) {
                    metronome.edit { $0.what = what }
                } picture: { narrow in
                    if let bar = pictures[what] {
                        if narrow { PolkaClickDots(levels: bar.levels) } else { PolkaClickBarPicture(bar: bar) }
                    }
                }
            }
            PolkaPanelHeading(title: text["polkaPiece.metronome.release"])
            silenceCard
            PolkaPanelHeading(title: text["polkaPiece.metronome.sense"])
            PolkaClickCard(options: ClickSense.allCases) { sense in
                PolkaChoiceRow(title: text["polkaPiece.metronome.sense.\(sense.rawValue)"], chosen: choices.sense == sense,
                               action: { choices.sense = sense }, framed: false)
            }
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
                            isOn: Binding(get: { pattern.silence }, set: { on in metronome.edit { $0.silence = on } }))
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

/// The words of a metronome's panel and the metronome's switch, on `paper` between the panel's header and its body: «Играю вместе с
/// ним» for the notes (IN-27, `PolkaMetronomeWith`), the bar's beats for a PDF (PD-12).
struct PolkaMetronomeSwitchRow<Words: View>: View {
    let text: UIText
    var hint: String?
    @ViewBuilder let words: Words
    @ObservedObject private var metronome = Metronome.shared

    var body: some View {
        HStack(spacing: PolkaSpace.md) {
            words
            Spacer(minLength: 0)
            PolkaSwitch(isOn: Binding(get: { metronome.running }, set: { on in
                if on != metronome.running { metronome.toggle() }
            }), name: text["polkaPiece.metronome"], hint: hint)
                .fixedSize()
        }
        .padding(.horizontal, PolkaSpace.lg)
        .padding(.vertical, PolkaSpace.sm)
        .background(PolkaColor.paper)
        .overlay(alignment: .bottom) { PolkaRule() }
    }
}

/// «Играю вместе с ним» under the metronome's header in the notes.
struct PolkaMetronomeWith: View {
    let text: UIText

    var body: some View {
        PolkaMetronomeSwitchRow(text: text, hint: text["polkaPiece.metronome.with.hint"]) {
            PolkaTitleAndDetail(title: text["polkaPiece.metronome.with"], detail: text["polkaPiece.metronome.with.detail"])
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true)
        }
    }
}

/// The two tempos of the metronome (IN-27), in the meter's beats: «С музыкой» is the notes', at the speed they sound at, and
/// only said; «Без музыки» is the metronome's alone, set with − and + at any time, the notes' until the musician sets another,
/// and «Темп пьесы» brings the notes' back. The words give way to the number: where both do not fit on a line, as at the
/// accessibility sizes of text, it stands under them (E-metro-11).
struct PolkaMetronomeTempo: View {
    let text: UIText
    @ObservedObject private var metronome = Metronome.shared

    var body: some View {
        PolkaCard(row: true) {
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                withMusic
                PolkaRule()
                row("polkaPiece.metronome.alone", detail: text["polkaPiece.metronome.alone.detail"]) { stepper }
                if metronome.own != nil {
                    Button(text["polkaPiece.metronome.pieceTempo"], action: metronome.followNotes)
                        .buttonStyle(.polka(.normal, place: .panel))
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
        }
    }

    private var withMusic: some View {
        let mark = TempoReading.mark(metronome.note.sign, String(metronome.followed))
        let detail = text.format("polkaPiece.metronome.withMusic.detail", mark)
        return row("polkaPiece.metronome.withMusic", detail: detail, marked: PolkaTempoMark.line(detail, PolkaType.caption)) {
            Text(PolkaTempoMark.line(mark, PolkaType.label)).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).lineLimit(1).fixedSize()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text["polkaPiece.metronome.withMusic"])
        .accessibilityValue(text.perMinute(metronome.followed, metronome.note))
    }

    private var stepper: some View {
        let name = text["polkaPiece.metronome.tempo"], bpm = metronome.byItself
        return PolkaTempo(value: String(bpm), caption: nil, name: name,
                          slower: PolkaAction(title: text.format("polkaPiece.metronome.less", name)) { metronome.slower() },
                          faster: PolkaAction(title: text.format("polkaPiece.metronome.more", name)) { metronome.faster() },
                          canSlow: bpm > Metronome.minBpm, canSpeed: bpm < Metronome.maxBpm, accelerates: true,
                          spoken: text.perMinute(bpm, metronome.note))
    }

    /// A tempo's name over what it is, and `value` at its end, or under them where there is no room.
    private func row(_ name: String, detail: String, marked: AttributedString? = nil, @ViewBuilder value: () -> some View) -> some View {
        let words = PolkaTitleAndDetail(title: text[name], detail: detail, marked: marked).accessibilityHidden(true), number = value()
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaSpace.md) {
                words
                Spacer(minLength: 0)
                number
            }
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                words
                number
            }
        }
        .frame(minHeight: PolkaSize.control)
    }
}

/// The choices of one question as one white card, a hairline between two rows (IN-27).
private struct PolkaClickCard<Option: Hashable, Row: View>: View {
    let options: [Option]
    @ViewBuilder let row: (Option) -> Row

    var body: some View {
        VStack(spacing: 0) {
            ForEach(options, id: \.self) { option in
                if option != options.first { PolkaRule() }
                row(option)
            }
        }
        .polkaRaised()
    }
}

/// One of «Когда щёлкает» or «Что щёлкает»: the kit's choice row (its circle, words and look, PolkaChoices) with a picture at its end,
/// where there is room for it beside the name, a narrower one where there is less («Только между долями»; B-44), none in a large text or a
/// narrow panel. The picture is not VoiceOver's: the name says it.
struct PolkaClickChoice<Picture: View>: View {
    let title: String
    let chosen: Bool
    let action: () -> Void
    /// The picture, or its narrower form.
    @ViewBuilder let picture: (_ narrow: Bool) -> Picture

    var body: some View {
        Button(action: action) {
            ViewThatFits(in: .horizontal) {
                pictured(narrow: false)
                pictured(narrow: true)
                row { PolkaTitleAndDetail(title: title, detail: nil).fixedSize(horizontal: false, vertical: true) }
            }
            .padding(.horizontal, PolkaSpace.md)
            .padding(.vertical, PolkaSpace.sm)
        }
        .buttonStyle(PolkaChoiceRowStyle(chosen: chosen, framed: false))
        .polkaSelected(chosen)
        .accessibilityLabel(title)
    }

    /// The name on one line and the picture at the row's end.
    func pictured(narrow: Bool) -> some View {
        row {
            PolkaTitleAndDetail(title: title, detail: nil).fixedSize().frame(maxWidth: .infinity, alignment: .leading)
            picture(narrow)
        }
    }

    private func row(@ViewBuilder _ words: () -> some View) -> some View {
        HStack(spacing: PolkaSpace.md) {
            PolkaChoiceMark(chosen: chosen)
            words()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// When it clicks (IN-27): the count's beats, the line where the music comes in and the music's beats, hollow where there is no
/// click and paler as it fades.
private struct PolkaClickWhenPicture: View {
    let when: ClickWhen

    /// How strong the music's beats are drawn; the count's are one fewer.
    private static let whole: [Double] = [1, 1, 1, 1]
    private static let fading: [Double] = [PolkaCountMeasure.fadeFirst, PolkaCountMeasure.fadeSecond, PolkaCountMeasure.fadeThird, 0]

    var body: some View {
        HStack(spacing: PolkaCountMeasure.pictureGap) {
            ForEach(Self.whole.indices.dropFirst(), id: \.self) { _ in
                Circle().fill(when.counts ? PolkaColor.ink : Color.clear)
                    .overlay { if !when.counts { Circle().strokeBorder(PolkaColor.controlBorder, lineWidth: PolkaMeasure.controlBorderWidth) } }
                    .frame(width: PolkaCountMeasure.pictureDot, height: PolkaCountMeasure.pictureDot)
            }
            Rectangle().fill(PolkaColor.edge).frame(width: PolkaCountMeasure.pictureLine, height: PolkaCountMeasure.pictureLineHeight)
            ForEach(Array((when == .count ? Self.fading : Self.whole).enumerated()), id: \.offset) { _, strength in
                Circle().fill(PolkaColor.ink).opacity(strength)
                    .frame(width: PolkaCountMeasure.pictureDot, height: PolkaCountMeasure.pictureDot)
            }
        }
        .accessibilityHidden(true)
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

/// The same bar in a column of its own (IN-27): every beat as wide, the parts of one sharing its room, so the beats of all the rows
/// stand one under another.
struct PolkaClickBarPicture: View {
    let bar: ClickBar

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(bar.levels.enumerated()), id: \.offset) { _, level in
                PolkaClickDots(levels: [level])
                    .frame(width: PolkaSpace.md)
                    .frame(width: PolkaCountMeasure.pictureBeat / CGFloat(bar.parts), alignment: .leading)
            }
        }
        .frame(width: PolkaCountMeasure.pictureBar, alignment: .leading)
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
                    .fill(clicks ? PolkaColor.ink : PolkaColor.raised)
                    .overlay { Capsule().strokeBorder(clicks ? PolkaColor.ink : PolkaColor.controlBorder, lineWidth: PolkaSize.lineWidth) }
                    .frame(maxWidth: .infinity)
                    .frame(height: PolkaSpace.sm)
            }
        }
        .accessibilityHidden(true)
    }
}
