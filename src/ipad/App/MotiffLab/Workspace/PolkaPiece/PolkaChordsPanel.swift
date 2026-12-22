import SwiftUI

/// «Аккорды по кругу» (canvas B-49; brief 4.4.15), opened from «Инструменты» in its place: the switch that sounds the
/// chords of the chosen place round as an accompaniment, the melody silent; while it is on, the bar that sounds now and
/// the one after; the place's chords bar by bar; and where the accompaniment is silent, said in words (a bar with no
/// chord, a chord with no name). Every chord is the app's reading of the notes, so it wears the kit's «Аккорд
/// приложения, предположенный»: `app` words in a dashed `app` outline, the one sounding now filled. Captions name a
/// bar by its number alone, «3.» (the owner's rule of 22.12); VoiceOver hears «такт 3, ми мажор». The round is the
/// model's (PolkaChordRound); this only shows it and turns it. With no place the panel's first line says so with the
/// way to choose one (PolkaNoPlaceLine); in a place with no chord to sound the switch is not offered and a grey line
/// says «Аккорд не найден» (brief 7.1 rules 13 and 19). Correcting a chord is a later stage's.
struct PolkaChordsPanel: View {
    let session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var chords: PolkaChordRound
    let layout: PolkaPiecePanelLayout
    let close: () -> Void
    let resize: (PolkaPanelHeight) -> Void

    init(session: PolkaPieceSession, layout: PolkaPiecePanelLayout, close: @escaping () -> Void, resize: @escaping (PolkaPanelHeight) -> Void) {
        self.session = session
        selection = session.score.selectionModel
        chords = session.tools.chords
        self.layout = layout
        self.close = close
        self.resize = resize
    }

    private var text: UIText { session.text }

    /// Why the round cannot be turned on: no place, the sound still loading, or the place's chords not read yet.
    private var waits: String? {
        PolkaNoPlaceLine.waits(selection.selection, text) ?? session.soundWaits ?? (chords.offered ? nil : text["polkaPiece.chords.none"])
    }

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.chords"], icon: .loop,
                            place: selection.selection.map { session.panelPlace($0) }, text: text,
                            close: close, resize: resize) {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                if selection.selection == nil { PolkaNoPlaceLine(session: session) }
                if selection.selection != nil, chords.noChord {
                    PolkaMissingLine(words: text["polkaPiece.chords.none"]).accessibilityIdentifier("ml-chords-none")
                } else {
                    PolkaCard {
                        PolkaToggle(title: text["polkaPiece.chords"], detail: text["polkaPiece.chords.detail"],
                                    isOn: Binding(get: { chords.on }, set: { chords.set($0) }), unavailable: waits)
                    }
                    .accessibilityIdentifier("ml-chords-switch")
                }
                if chords.on, let now = chords.now, chords.bars.indices.contains(now) {
                    PolkaPanelHeading(title: text["polkaPiece.chords.sounds"])
                    PolkaChordsNow(now: chords.bars[now], next: chords.next.flatMap { chords.bars.indices.contains($0) ? chords.bars[$0] : nil }, text: text)
                }
                if !chords.bars.isEmpty {
                    PolkaPanelHeading(title: text["polkaPiece.chords.byBars"])
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: PolkaSize.reach), spacing: PolkaSpace.sm)], spacing: PolkaSpace.sm) {
                        ForEach(Array(chords.bars.enumerated()), id: \.element.id) { index, bar in
                            PolkaChordCell(bar: bar, now: chords.on && index == chords.now, text: text)
                        }
                    }
                    if let silent = Self.silentWords(chords.bars, text) {
                        PolkaAnswerCard(.missing, title: text["polkaPiece.chords.silentWhere"], lead: silent) {}
                    }
                }
            }
            .accessibilityIdentifier("ml-chords-panel")
        }
    }

    /// Where the accompaniment is silent, in words: «В 1. и 5. аккорда нет. В 8. у аккорда нет имени, поэтому он не
    /// звучит.», the pickup in words («В затакте…»); nil where every bar sounds.
    nonisolated static func silentWords(_ bars: [ChordRoundAnswer.Bar], _ text: UIText) -> String? {
        let kinds: [(state: ChordRoundAnswer.Bar.State, key: String)] = [(.silent, "polkaPiece.chords.silentIn"), (.unnamed, "polkaPiece.chords.unnamedIn")]
        let sentences = kinds.compactMap { kind -> String? in
            let numbers = bars.filter { $0.state == kind.state }.map { $0.bar == 0 ? text["polkaPiece.chords.inPickup"] : barsSpan($0.bar, $0.bar, pickupBeat: nil) }
            return numbers.isEmpty ? nil : text.format(kind.key, listed(numbers, text))
        }
        return sentences.isEmpty ? nil : sentences.joined(separator: " ")
    }

    /// «1., 5. и 8.», in the interface's language.
    private nonisolated static func listed(_ items: [String], _ text: UIText) -> String {
        let formatter = ListFormatter()
        formatter.locale = Locale(identifier: text.language == "ru" ? "ru_RU" : "en_GB")
        return formatter.string(from: items) ?? items.joined(separator: ", ")
    }
}

/// «Что звучит» (B-49): the bar that sounds now with its chord, large and in `app`, and beside it the one after.
/// VoiceOver reads the two as one line each, «сейчас, такт 3, ми мажор».
private struct PolkaChordsNow: View {
    let now: ChordRoundAnswer.Bar
    let next: ChordRoundAnswer.Bar?
    let text: UIText

    var body: some View {
        PolkaCard {
            HStack(alignment: .top, spacing: PolkaSpace.lg) {
                half(now, key: "polkaPiece.chords.now", colour: PolkaColor.app)
                if let next {
                    Rectangle().fill(PolkaColor.hair).frame(width: PolkaSize.lineWidth)
                    half(next, key: "polkaPiece.chords.next", colour: PolkaColor.ink)
                }
            }
        }
    }

    private func half(_ bar: ChordRoundAnswer.Bar, key: String, colour: Color) -> some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            Text(text.format(key, barsSpan(bar.bar, bar.bar, pickupBeat: nil))).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
            Text(PolkaChordCell.words(bar, text)).polkaText(bar.state == .chord ? PolkaType.titlePanel : PolkaType.label)
                .foregroundStyle(bar.state == .chord ? colour : PolkaColor.textMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text.format(key, barsText(bar.bar, bar.bar, text)) + ", " + PolkaChordRound.spoken(bar, text))
    }
}

/// A bar of «Аккорды места, по тактам» (B-49): its number over its chord. A chord is the app's guess: `app` words in a
/// dashed `app` outline, filled `app` while it sounds now; a bar with no chord, «тишина», and a chord with no name,
/// «без имени», are grey plates, the second outlined. At least a touch target high; it is read, not pressed.
struct PolkaChordCell: View {
    let bar: ChordRoundAnswer.Bar
    let now: Bool
    let text: UIText

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        VStack(spacing: PolkaSpace.xxs) {
            Text(barsSpan(bar.bar, bar.bar, pickupBeat: nil)).polkaText(PolkaType.small)
            Text(Self.words(bar, text)).polkaText(bar.state == .chord ? PolkaType.appLabel : PolkaType.small)
                .lineLimit(2).multilineTextAlignment(.center)
        }
        .foregroundStyle(ink)
        .padding(.horizontal, PolkaSpace.xs)
        .frame(maxWidth: .infinity, minHeight: PolkaSize.touchMin)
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
        return now ? PolkaColor.paper : PolkaColor.app
    }

    private var fill: Color {
        guard bar.state == .chord else { return PolkaColor.surface2 }
        return now ? PolkaColor.app : PolkaColor.paper
    }

    @ViewBuilder private func outline(_ shape: RoundedRectangle) -> some View {
        switch bar.state {
        case .chord:
            shape.strokeBorder(PolkaColor.app, style: StrokeStyle(lineWidth: PolkaMeasure.controlBorderWidth, lineCap: PolkaSize.guessDashCap,
                                                                  dash: now ? [] : PolkaSize.guessDash))
        case .unnamed:
            shape.strokeBorder(PolkaColor.line, lineWidth: PolkaSize.lineWidth)
        case .silent:
            EmptyView()
        }
    }
}
