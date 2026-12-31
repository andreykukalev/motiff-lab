import SwiftUI

/// «Как устроена» of the whole piece (canvas VP-13, B-16): what opens from it.
struct PolkaStructurePanel: View {
    let layout: PolkaPiecePanelLayout
    let text: UIText
    let playNow: () -> Void
    let close: () -> Void

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.structure"], icon: .whole, text: text, close: close) {
            PolkaMoreItem(title: text["polkaPiece.playNow"], sign: .icon(.keys), close: {}, action: playNow)
                .accessibilityIdentifier("ml-play-now")
        }
    }
}

/// «Сыграть сразу» (canvas VP-14, B-113; brief 4.7.9): the place, the chords it seems to be built on, and a card each for the bass of
/// three kinds, the chords and the beginning of the melody, whose Play goes round; and whether the app plays the melody meanwhile. Where the
/// chords are not read surely, or a try stands in the place, only the melody is there, and a line says so. PolkaPlayNow owns it all; `byChords` opens «Играть по
/// аккордам» at the notes, where the chords sound.
struct PolkaPlayNowPanel: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject private var now: PolkaPlayNow
    @ObservedObject private var line: PolkaToolsLine
    @ObservedObject private var standing: PolkaStandingTries
    let layout: PolkaPiecePanelLayout
    let byChords: () -> Void
    let close: () -> Void

    init(session: PolkaPieceSession, layout: PolkaPiecePanelLayout, byChords: @escaping () -> Void, close: @escaping () -> Void) {
        self.session = session
        now = session.offers.playNow
        line = session.offers.line
        standing = session.tools.drafts.standing
        self.layout = layout
        self.byChords = byChords
        self.close = close
    }

    private var text: UIText { session.text }

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.playNow"], icon: .keys, place: now.place?.row(in: session), text: text, close: close) {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                if let place = now.place {
                    if let tried = standing.over(place.ticks) {
                        PolkaTryStandsLine(standing: standing, one: tried, text: text)
                    } else {
                        chords(place.offers)
                    }
                    if !place.offers.basses.isEmpty {
                        bass(place.offers)
                        card(.chords, detail: text["polkaPiece.playNow.chords.detail"]) {
                            byChords()
                            now.press(.chords)
                        }
                    }
                    melody(place.offers.melody)
                    if session.handsApart, !place.offers.basses.isEmpty {
                        PolkaCard {
                            PolkaToggle(title: text["polkaPiece.playNow.together"], detail: text["polkaPiece.playNow.together.detail"],
                                        isOn: Binding(get: { now.together }, set: { now.play(together: $0) }), framed: true)
                        }
                    }
                } else {
                    PolkaNoPlaceLine(session: session)
                }
            }
        }
    }

    @ViewBuilder private func chords(_ offers: PlayNowAnswer) -> some View {
        if offers.chords.isEmpty {
            Text(text["polkaPiece.playNow.unclear"]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted).fixedSize(horizontal: false, vertical: true)
        } else {
            PolkaFlow(spacing: PolkaSpace.sm, lineSpacing: PolkaSpace.sm) {
                ForEach(offers.chords, id: \.symbol) { PolkaGuessedChord(chord: $0) }
            }
            Text(text[Self.guess(offers.chords.count)]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The words under the chords, by how many there are.
    nonisolated static func guess(_ chords: Int) -> String {
        switch chords {
        case 1: "polkaPiece.playNow.guess.one"
        case 2: "polkaPiece.playNow.guess.two"
        default: "polkaPiece.playNow.guess"
        }
    }

    @ViewBuilder private func bass(_ offers: PlayNowAnswer) -> some View {
        let written = (offers.basses.first { $0.kind == now.bass } ?? offers.basses.first)?.mei
        card(.bass, picture: written.map { picture(offers.melody.bars, written: $0) }) {
            now.press(.bass)
        } over: {
            PolkaSegments(name: text["polkaPiece.playNow.bass"], options: offers.basses.map { PolkaOption(value: $0.kind, title: text["polkaPiece.playNow.bass.\($0.kind.rawValue)"]) },
                          selection: Binding(get: { now.bass }, set: { now.choose($0) }))
        }
    }

    private func melody(_ melody: PlayNowAnswer.Melody) -> some View {
        card(.melody, picture: picture(melody.bars)) { now.press(.melody) }
    }

    /// The notes of `bars`, the top staff or the bass music-core `wrote`.
    private func picture(_ bars: ClosedRange<Int>, written: String? = nil) -> PolkaExcerptImages.Key {
        PolkaExcerptImages.Key(piece: session.piece.id, notes: session.score.renders.engravings, bars: bars, semitones: session.player.sound.semitones, written: written)
    }

    private func card(_ part: PolkaPlayNow.Part, detail: String? = nil, picture: PolkaExcerptImages.Key? = nil, press: @escaping () -> Void) -> some View {
        card(part, detail: detail, picture: picture, press: press) { EmptyView() }
    }

    /// A part's card: its name, `over` its notes, and the round Play at their end.
    private func card<Over: View>(_ part: PolkaPlayNow.Part, detail: String? = nil, picture: PolkaExcerptImages.Key? = nil, press: @escaping () -> Void,
                                  @ViewBuilder over: () -> Over) -> some View {
        let title = text["polkaPiece.playNow.\(part.rawValue)"]
        let sounding = now.part == part
        return PolkaCard {
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                if picture != nil { PolkaTitleAndDetail(title: title, detail: detail) }
                over()
                HStack(spacing: PolkaSpace.md) {
                    if let picture {
                        PolkaExcerptStart(images: session.phrases.excerpts, key: picture, wide: true)
                    } else {
                        PolkaTitleAndDetail(title: title, detail: detail)
                        Spacer(minLength: 0)
                    }
                    PolkaPlayNowButton(sounding: sounding, name: text.format(sounding ? "polkaPiece.playNow.stop" : "polkaPiece.playNow.play", title), press: press)
                        .polkaUnavailable(session.soundWaits)
                        .accessibilityIdentifier("ml-play-now-\(part.rawValue)")
                }
            }
        }
    }
}

/// The round Play of a part, Pause while it sounds.
private struct PolkaPlayNowButton: View {
    let sounding: Bool
    let name: String
    let press: () -> Void
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        Button(action: press) {
            PolkaIcon(sounding ? .pause : .play, size: PolkaMeasure.iconLarge)
                .foregroundStyle(PolkaColor.paper)
                .frame(width: PolkaMeasure.wholePiecePlay, height: PolkaMeasure.wholePiecePlay)
                .background(enabled ? PolkaColor.ink : PolkaColor.nodata, in: Circle())
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaMeasure.wholePiecePlay / 2))
        .accessibilityLabel(name)
        .help(name)
    }
}

/// A chord the app reads in the place: the kit's «Аккорд приложения, предположенный», `app` words in a dashed `app` outline.
private struct PolkaGuessedChord: View {
    let chord: PlayNowAnswer.Chord

    var body: some View {
        Text(chord.symbol).polkaText(PolkaType.appLabel).foregroundStyle(PolkaColor.app)
            .padding(.horizontal, PolkaSpace.md)
            .padding(.vertical, PolkaSpace.xs)
            .overlay {
                RoundedRectangle(cornerRadius: PolkaToolMeasure.chordRadius)
                    .strokeBorder(PolkaColor.app, style: StrokeStyle(lineWidth: PolkaMeasure.controlBorderWidth, lineCap: PolkaSize.guessDashCap, dash: PolkaSize.guessDash))
            }
            .accessibilityLabel(chord.name.isEmpty ? chord.symbol : chord.name)
    }
}

extension PolkaPlayNow.Place {
    /// It as a panel's row writes it: the musician's section by its name in their hand, the line at the cursor, dashed, or the place they
    /// chose.
    @MainActor func row(in session: PolkaPieceSession) -> PolkaPanelPlace {
        let (bars, text, read) = (session.address(of: chosen), session.text, offers.place)
        if read.section {
            return PolkaPanelPlace(name: read.name.isEmpty ? text["polkaPiece.playNow.section"] : read.name, handwritten: !read.name.isEmpty, bars: bars.text,
                                   barsSpoken: bars.words(text))
        }
        if theirs || session.score.selectionModel.phrases?.place(selected: ticks) != nil { return session.panelPlace(chosen) }
        return PolkaToolsLine.row(at: bars, left: session.offers.line.left, text)
    }
}
