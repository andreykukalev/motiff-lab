import SwiftUI

/// The notes' tempo on the shelf (kit of 29.12, «Темп»; canvas NT-01, IN-22): «− ♪ = 101 +» over «(0.7×)», the tempo that
/// sounds and its share of the piece's; over «до 144» while the ramp has not come to its target. − and + go by a metronome's
/// marks, faster the longer they are held; the number opens the tempo's window and is lit while it is open. The
/// number alone where the shelf has no room for − and + (a third of the screen), whose −1 and +1 are the window's. Set by
/// hand, the tempo ends the ramp (TempoSetting).
struct PolkaPieceTempo: View {
    let session: PolkaPieceSession
    @ObservedObject var tempo: TempoSetting
    /// Why the tempo cannot change now (the sound not ready).
    let unavailable: String?
    /// Kept by the shelf, whose rows change as the iPad turns, so that the window stays open (E-speed-4).
    @Binding var open: Bool

    init(session: PolkaPieceSession, unavailable: String?, open: Binding<Bool>) {
        self.session = session
        tempo = session.player.tempo
        self.unavailable = unavailable
        _open = open
    }

    private var text: UIText { session.text }

    var body: some View {
        // «− N +» where the shelf gives it the room, else the number alone (PolkaShelfLayout decides the room).
        ViewThatFits(in: .horizontal) {
            control(compact: false)
            control(compact: true)
        }
        .polkaPopover(isPresented: $open, arrowEdge: .bottom) { PolkaPieceTempoWindow(session: session) }
    }

    private func control(compact: Bool) -> some View {
        let words = PolkaTempoWords(text, tempo.reading)
        let target = tempo.ramp.flatMap { $0.next == nil ? nil : $0.ramp.target }
        let number = words.number(tempo.share)
        return PolkaTempo(value: number,
                          caption: target.map { text.format("polkaPiece.tempo.upTo", words.beats($0)) } ?? words.share(tempo.share),
                          marked: PolkaTempoMark.line(number, PolkaTempoLook.shelf.number), captionIcon: .stopwatch,
                          name: text["polkaPiece.tempo.name"],
                          slower: PolkaAction(title: text["polkaPiece.slower"]) { step(up: false) },
                          faster: PolkaAction(title: text["polkaPiece.faster"]) { step(up: true) },
                          canSlow: tempo.share > TempoShare.range.lowerBound, canSpeed: tempo.share < TempoShare.range.upperBound,
                          open: PolkaAction(title: text["polkaPiece.tempo.open"], perform: show), accelerates: true,
                          look: .shelf, compact: compact, lit: open,
                          spoken: [words.spoken(tempo.share), target.map { text.format("polkaPiece.tempo.upTo", words.spokenNumber($0)) }]
                              .compactMap { $0 }.joined(separator: ", "))
            .polkaUnavailable(unavailable)
    }

    private func step(up: Bool) {
        tempo.share = tempo.stepped(up: up)
    }

    private func show() {
        PolkaSpeed.untilDrawn(PolkaSpeed.speedPopoverFirstFrame)
        open.toggle()
    }
}

/// The tempo's window made once a run ahead of its first touch (PolkaMadeAhead): its slider, switch and buttons cost iPadOS
/// some 0.35 s the first time (docs/performance-baseline.md). It is made when the notes are on the screen, after the
/// piece's opening and as a rule while the sound still loads, when the tempo cannot be touched yet.
struct PolkaPieceTempoAhead: View {
    let session: PolkaPieceSession

    var body: some View {
        PolkaMadeAhead(once: .speedPopover, ready: session.score.whenRendered) { PolkaPieceTempoWindow(session: session) }
    }
}
