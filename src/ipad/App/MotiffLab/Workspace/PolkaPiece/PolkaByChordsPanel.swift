import SwiftUI

/// «Играть по аккордам» at the notes (canvas B-112, VP-16; brief 4.7.6): the chord that sounds now and the one after, what each does in the
/// key, the chords over the notes, and who plays the harmony. The chords are the app's reading (PolkaChordRound), so they wear `app`;
/// what sounds is PolkaPlayNow's.
struct PolkaByChordsPanel: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject private var now: PolkaPlayNow
    @ObservedObject private var line: PolkaToolsLine
    @ObservedObject private var chords: PolkaChordRound
    @ObservedObject private var standing: PolkaStandingTries
    let layout: PolkaPiecePanelLayout
    let close: () -> Void

    init(session: PolkaPieceSession, layout: PolkaPiecePanelLayout, close: @escaping () -> Void) {
        self.session = session
        now = session.offers.playNow
        line = session.offers.line
        chords = session.tools.chords
        standing = session.tools.drafts.standing
        self.layout = layout
        self.close = close
    }

    private var text: UIText { session.text }

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.byChords"], icon: .chord, place: now.place?.row(in: session), text: text, close: close) {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                if now.place == nil { PolkaNoPlaceLine(session: session) }
                if let place = now.place, let tried = standing.over(place.ticks) { PolkaTryStandsLine(standing: standing, one: tried, text: text) }
                if let index = chords.now, chords.bars.indices.contains(index) {
                    sounding(chords.bars[index], next: chords.next.flatMap { chords.bars.indices.contains($0) ? chords.bars[$0] : nil })
                }
                PolkaCard {
                    VStack(alignment: .leading, spacing: PolkaSpace.md) {
                        PolkaToggle(title: text["polkaPiece.byChords.over"], detail: text["polkaPiece.byChords.over.detail"],
                                    isOn: Binding(get: { now.overNotes }, set: { now.show(overNotes: $0) }))
                        if session.handsApart {
                            PolkaRule(colour: PolkaColor.line)
                            PolkaToggle(title: text["polkaPiece.byChords.yours"], detail: text["polkaPiece.byChords.yours.detail"],
                                        isOn: Binding(get: { now.together }, set: { now.play(together: $0) }))
                        }
                    }
                }
            }
        }
    }

    private func sounding(_ bar: ChordRoundAnswer.Bar, next: ChordRoundAnswer.Bar?) -> some View {
        PolkaCard {
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                PolkaPanelHeading(title: text["polkaPiece.byChords.now"])
                PolkaFlow(spacing: PolkaSpace.md, lineSpacing: PolkaSpace.sm) {
                    chord(bar, PolkaType.titlePanel, colour: bar.state == .chord ? PolkaColor.app : PolkaColor.textMuted, before: "polkaPiece.chords.now")
                    if let next {
                        PolkaIcon(.right, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.textMuted).accessibilityHidden(true)
                        chord(next, PolkaType.label, colour: PolkaColor.ink, before: "polkaPiece.byChords.next", said: true)
                    }
                }
            }
        }
    }

    /// A bar's chord and what it does in the key, with `before` said before them, and shown after them where it is `said`.
    private func chord(_ bar: ChordRoundAnswer.Bar, _ type: PolkaTextStyle, colour: Color, before: String, said: Bool = false) -> some View {
        let does = Self.does(bar.function).map { text[$0] }
        return HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.sm) {
            Text(PolkaChordCell.words(bar, text)).polkaText(bar.own ? PolkaType.handMark : type).foregroundStyle(bar.own ? PolkaColor.pencil : colour)
            if let does { Text(does).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted) }
            if said { Text(text[before]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([text[before], PolkaChordRound.spoken(bar, text), does].compactMap { $0 }.joined(separator: ", "))
    }

    /// The words' key of what a chord does in the key; nil where the app does not read it surely.
    nonisolated static func does(_ function: ChordRoundAnswer.Bar.Function) -> String? {
        function == .none ? nil : "polkaPiece.byChords.\(function.rawValue)"
    }
}
