import SwiftUI

/// What «Аккорды по кругу» holds in its card of «Инструменты» (canvas B-49; brief 4.4.15): the switch that sounds the
/// chords of the chosen place round as an accompaniment, the melody silent; while it is on, the chord that sounds now and
/// the one after; the place's chords bar by bar; and where the accompaniment is silent, said in words (a bar with no
/// chord, a chord with no name). Every chord is the app's reading of the notes, so it wears the kit's «Аккорд
/// приложения, предположенный»: `app` words in a dashed `app` outline, the one sounding now filled. A
/// bar goes by its number alone, «3.» (the owner's rule of 22.12); VoiceOver hears «такт 3, ми мажор». The round is the
/// model's (PolkaChordRound); this only shows it and turns it. With no place it takes the line with the cursor (PolkaToolsLine); where a try stands in the place, the card says that instead (PolkaTryStandsLine). A chord the musician said stands in
/// their hand, and every chord leads to its sheet (PolkaCorrectChord).
struct PolkaChordsContents: View {
    let session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var chords: PolkaChordRound
    @ObservedObject var standing: PolkaStandingTries
    /// Why nothing can sound yet.
    let soundWaits: String?
    /// Opens the sheet of a bar's chord (PolkaOwnChordPanel).
    let correct: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var size

    init(session: PolkaPieceSession, soundWaits: String?, correct: @escaping (Int) -> Void) {
        self.session = session
        selection = session.score.selectionModel
        chords = session.tools.chords
        standing = session.tools.drafts.standing
        self.soundWaits = soundWaits
        self.correct = correct
    }

    private var text: UIText { session.text }

    /// Why the round cannot be turned on: the sound still loading, or the place's chords not read yet.
    private var waits: String? {
        soundWaits ?? (chords.offered || selection.selection == nil ? nil : text["polkaPiece.chords.none"])
    }

    private var on: Binding<Bool> {
        Binding { chords.on } set: { on in
            if on { session.offers.line.inPlace { await chords.begin() } } else { chords.set(false) }
        }
    }

    var body: some View {
        if let place = selection.selection, let tried = standing.over(place.onset..<place.end) {
            PolkaTryStandsLine(standing: standing, one: tried, text: text).polkaToolRow()
        } else {
            chordsOfPlace
        }
    }

    private var chordsOfPlace: some View {
        VStack(alignment: .leading, spacing: 0) {
            PolkaToggle(title: text["polkaPiece.chords.switch"], detail: text["polkaPiece.chords.detail"],
                        isOn: on, unavailable: waits)
                .accessibilityIdentifier("ml-chords-switch")
                .polkaToolRow()
            if !chords.bars.isEmpty {
                if chords.on, let now = chords.now, chords.bars.indices.contains(now) {
                    PolkaChordsNow(now: chords.bars[now], next: chords.next.flatMap { chords.bars.indices.contains($0) ? chords.bars[$0] : nil }, text: text)
                        .polkaToolRow(least: PolkaToolMeasure.chordsNow)
                }
                grid.padding(.vertical, PolkaSpace.xs).polkaToolRow()
                if let silent = Self.silentWords(chords.bars, text) {
                    Text(silent).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).fixedSize(horizontal: false, vertical: true)
                        .polkaToolRow()
                }
                fix
            }
        }
    }

    /// «Поправить аккорд в 8.» leads to the bar whose chord has no name, to give it one.
    private var fix: some View {
        let bar = PolkaCorrectChord.unnamed(chords.bars)
        let title = bar.map { text.format("polkaPiece.harmony.correctIn", BarSpan($0, $0).text) } ?? text["polkaPiece.harmony.correct"]
        return PolkaCorrectChord(chords: chords, title: title, bar: bar, text: text, plain: true, correct: correct)
    }

    /// Four in a row, two where a large text needs the room.
    private var grid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: PolkaToolMeasure.chordGap), count: size.isAccessibilitySize ? 2 : PolkaToolMeasure.chordColumns)
        return LazyVGrid(columns: columns, spacing: PolkaToolMeasure.chordGap) {
            ForEach(Array(chords.bars.enumerated()), id: \.element.id) { index, bar in
                PolkaChordCell(bar: bar, now: chords.on && index == chords.now, text: text)
            }
        }
    }

    /// Where the accompaniment is silent, in words: «В 1. и 5. аккорда нет, в 8. у аккорда нет имени: там сопровождение
    /// молчит», the pickup in words («В затакте…»); nil where every bar sounds.
    nonisolated static func silentWords(_ bars: [ChordRoundAnswer.Bar], _ text: UIText) -> String? {
        let listed = { (state: ChordRoundAnswer.Bar.State) -> String? in
            let numbers = bars.filter { $0.state == state }.map { $0.bar == 0 ? text["polkaPiece.chords.inPickup"] : barsSpan($0.bar, $0.bar, pickupBeat: nil) }
            return numbers.isEmpty ? nil : text.listed(numbers)
        }
        switch (listed(.silent), listed(.unnamed)) {
        case (nil, nil): return nil
        case (let silent?, nil): return text.format("polkaPiece.chords.silentIn", silent)
        case (nil, let unnamed?): return text.format("polkaPiece.chords.unnamedIn", unnamed)
        case (let silent?, let unnamed?): return text.format("polkaPiece.chords.silentAndUnnamedIn", silent, unnamed)
        }
    }
}

/// The chord that sounds now, in `app`, and the one after (B-49: «сейчас E  дальше Am»).
/// VoiceOver reads the two as one line each, «сейчас, такт 3, ми мажор».
private struct PolkaChordsNow: View {
    let now: ChordRoundAnswer.Bar
    let next: ChordRoundAnswer.Bar?
    let text: UIText

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.lg) {
            half(now, key: "polkaPiece.chords.now", colour: PolkaColor.app)
            if let next { half(next, key: "polkaPiece.chords.next", colour: PolkaColor.ink) }
        }
    }

    private func half(_ bar: ChordRoundAnswer.Bar, key: String, colour: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.sm) {
            Text(text[key]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted)
            Text(PolkaChordCell.words(bar, text)).polkaText(bar.own ? PolkaType.handMark : bar.state == .chord ? PolkaType.titlePanel : PolkaType.label)
                .foregroundStyle(bar.own ? PolkaColor.pencil : bar.state == .chord ? colour : PolkaColor.textMuted)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([text[key], barsText(bar.bar, bar.bar, text), PolkaChordRound.spoken(bar, text)].joined(separator: ", "))
    }
}

/// A bar of the place's chords (B-49): its number over its chord, the musician's own in their hand with a whole `pencil` outline. Else a chord is the app's guess: `app` words in a
/// dashed `app` outline, filled `app` while it sounds now; a bar with no chord, «тишина», is an empty frame, and a chord
/// with no name, «без имени», a grey plate. It is read, not pressed.
struct PolkaChordCell: View {
    let bar: ChordRoundAnswer.Bar
    let now: Bool
    let text: UIText

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        VStack(spacing: PolkaSpace.xxs) {
            Text(barsSpan(bar.bar, bar.bar, pickupBeat: nil)).polkaText(PolkaType.small)
            Text(Self.words(bar, text)).polkaText(bar.own ? PolkaType.handMark : bar.state == .chord ? PolkaType.appLabel : PolkaType.small)
                .lineLimit(2).multilineTextAlignment(.center)
        }
        .foregroundStyle(ink)
        .padding(.horizontal, PolkaSpace.xs)
        .frame(maxWidth: .infinity, minHeight: PolkaToolMeasure.chordCell)
        .background(fill, in: shape)
        .overlay { outline(shape) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(barsText(bar.bar, bar.bar, text) + ", " + PolkaChordRound.spoken(bar, text))
        .accessibilityValue(now ? text["polkaPiece.chords.now.spoken"] : "")
    }

    /// What the cell says under its number: the chord, «тишина» or «без имени».
    nonisolated static func words(_ bar: ChordRoundAnswer.Bar, _ text: UIText) -> String {
        switch bar.state {
        case .chord: return bar.symbol
        case .silent: return text["polkaPiece.chords.silent"]
        case .unnamed: return text["polkaPiece.chords.unnamed"]
        }
    }

    private var ink: Color {
        guard bar.state == .chord else { return PolkaColor.textMuted }
        if bar.own { return now ? PolkaColor.ink : PolkaColor.pencil }
        return now ? PolkaColor.onInk : PolkaColor.app
    }

    private var fill: Color {
        switch bar.state {
        case .chord where bar.own: now ? PolkaColor.on : PolkaColor.raised
        case .chord: now ? PolkaColor.app : PolkaColor.raised
        case .silent: Color.clear
        case .unnamed: PolkaColor.track
        }
    }

    @ViewBuilder private func outline(_ shape: RoundedRectangle) -> some View {
        switch bar.state {
        case .chord where bar.own:
            shape.strokeBorder(PolkaColor.pencil, lineWidth: PolkaMeasure.controlBorderWidth)
        case .chord:
            shape.strokeBorder(PolkaColor.app, style: StrokeStyle(lineWidth: PolkaMeasure.controlBorderWidth, lineCap: PolkaSize.guessDashCap,
                                                                  dash: now ? [] : PolkaSize.guessDash))
        case .unnamed:
            shape.strokeBorder(PolkaColor.controlBorder, lineWidth: PolkaMeasure.controlBorderWidth)
        case .silent:
            shape.strokeBorder(PolkaColor.line, lineWidth: PolkaSize.lineWidth)
        }
    }
}
