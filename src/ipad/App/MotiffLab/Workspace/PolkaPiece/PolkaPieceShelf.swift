import SwiftUI

/// The shelf (kit rules, «Области» and «Компоненты и состояния»: dark, always at the bottom, 72 high, Play 58; canvas B-62
/// to B-66, B-14, P-01) of stage 1: the place's block with the neighbouring stretches, a `ledge-3` divider, Play,
/// «Повтор», «±1 такт», «+ дальше», the tempo (PolkaSpeedControl: its number opens the speed's popover) and, where the
/// piece's hands can be heard apart, which hand sounds. In portrait it is two rows of Play's height, 124 high (P-01, kit rules «Платформа и экран»:
/// nothing goes into «Ещё»), the hands in the second. While the sound loads (B-14) what needs it cannot act and says why; with no place
/// its block says how to choose one, the place's items say they wait for one, and Play plays the piece from the sound's
/// position. The metronome, the instruments and «Спросить» are later stages'.
struct PolkaPieceShelf: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var tempo: TempoSetting
    let landscape: Bool
    /// Opens «Свой темп» from the speed's popover.
    let enterOwn: () -> Void

    init(session: PolkaPieceSession, landscape: Bool, enterOwn: @escaping () -> Void) {
        self.session = session
        selection = session.score.selectionModel
        tempo = session.player.tempo
        self.landscape = landscape
        self.enterOwn = enterOwn
    }

    private var text: UIText { session.text }

    var body: some View {
        PolkaShelfRows(landscape: landscape) {
            place
        } first: {
            PolkaPlayButton(playing: session.playing, title: playTitle, unavailable: soundWaits, action: session.play)
            placeItems
            if !landscape { Spacer(minLength: 0) }
            // One tempo in either shape, so its popover stays open through a turn (E-speed-4).
            tempoControl
            if landscape {
                hands
                Spacer(minLength: 0)
            }
        } second: {
            hands
        }
    }

    private var place: some View {
        guard let chosen = selection.selection else {
            return PolkaPlaceBlock(place: .empty(hint: text["polkaPiece.placeHint"]), spoken: text["polkaPiece.placeHint"],
                                   clear: PolkaAction(title: text["polkaPiece.clear"]) {})
        }
        let bars = session.bars(chosen.firstBar, chosen.lastBar)
        let name = text.count("polkaPiece.barCount", chosen.lastBar - chosen.firstBar + 1)
        return PolkaPlaceBlock(place: .bars(name: name, bars: bars), spoken: text.format("polkaPiece.place.spoken", bars),
                               clear: PolkaAction(title: text["polkaPiece.clear"]) { session.score.clearSelection() },
                               previous: PolkaAction(title: text["polkaPiece.previous"], perform: session.previousPlace),
                               next: PolkaAction(title: text["polkaPiece.next"], perform: session.nextPlace))
    }

    /// «Повтор», «±1 такт» and «+ дальше»: the place's, so they wait for one, and for the sound.
    @ViewBuilder private var placeItems: some View {
        let waits = soundWaits ?? (selection.selection == nil ? text["polkaPiece.choosePlaceFirst"] : nil)
        PolkaShelfItem(icon: .loop, title: text["polkaPiece.repeat"], spoken: text["polkaPiece.repeat.spoken"],
                       selected: session.repeating && selection.selection != nil, unavailable: waits, action: session.toggleRepeat)
        PolkaShelfItem(icon: .ctx, title: text["polkaPiece.around"], spoken: text["polkaPiece.around.spoken"],
                       selected: session.around, unavailable: waits, action: session.listenAround)
        PolkaShelfItem(icon: .join, title: text["polkaPiece.join"], spoken: text["polkaPiece.join.spoken"],
                       selected: session.joined != nil && session.joined == selection.selection, unavailable: waits,
                       action: session.joinNext)
    }

    /// The tempo: «70 %», or while the ramp runs the tempo it has come to and its target, «75 % → 100». Set by hand,
    /// it ends the ramp (TempoSetting).
    private var tempoControl: some View {
        let value = tempo.ramp.map { text.format("polkaPiece.tempo.ramp", String(tempo.percent), String($0.ramp.target)) }
        return PolkaSpeedControl(percent: Binding(get: { tempo.percent }, set: { tempo.percent = $0 }), text: text,
                                 caption: text["polkaPiece.tempo"], reading: tempo.reading, value: value) { close in
            PolkaPieceSpeed(session: session) {
                close() // E-speed-5: no popover under the dialog
                enterOwn()
            }
        }
    }

    /// Which hand sounds (B-105), where the piece's notes hold the hands apart.
    @ViewBuilder private var hands: some View {
        if session.handsApart {
            PolkaSegments(name: text["polkaPiece.hands"], options: [
                PolkaOption(value: PlayerHands.left, title: text["polkaPiece.hands.left"]),
                PolkaOption(value: PlayerHands.both, title: text["polkaPiece.hands.both"]),
                PolkaOption(value: PlayerHands.right, title: text["polkaPiece.hands.right"]),
            ], selection: Binding(get: { session.hands }, set: { session.player.hands = $0 }), surface: .shelf)
            .fixedSize()
            .polkaUnavailable(soundWaits)
        }
    }

    /// Why what needs the sound cannot act yet: it is loading, or it could not load.
    private var soundWaits: String? {
        if session.soundFailed { return text["polkaPiece.soundFailed"] }
        return session.ready ? nil : text["polkaPiece.soundLoading.short"]
    }

    private var playTitle: String {
        if session.playing { return text["polkaPiece.pause"] }
        return text[selection.selection == nil ? "polkaPiece.listenPiece" : "polkaPiece.listenPlace"]
    }
}
