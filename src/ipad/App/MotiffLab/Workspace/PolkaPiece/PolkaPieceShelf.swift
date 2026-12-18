import SwiftUI

/// The shelf (kit rules, «Области» and «Компоненты и состояния»: dark, always at the bottom, 72 high, Play 58; canvas B-62
/// to B-66, C-04, C-05, B-14, P-01) of stage 1: the place's block (with the neighbouring own phrases when one is chosen,
/// brief 4.3.12), a `ledge-3` divider, Play, «Повтор», «Такт до места», «Добавить такт N», the tempo (PolkaSpeedControl:
/// its number opens the speed's popover) and, where the piece's hands can be heard apart, which hand sounds. In portrait
/// it is two rows of Play's height, 124 high (P-01, kit rules «Платформа и экран»: nothing goes into «Ещё»), the hands in
/// the second. While the sound loads (B-14) what needs it cannot act and says why; with no place its block says how to
/// choose one, the place's items say they wait for one, and Play plays the piece from the cursor. The metronome, the
/// instruments and «Спросить» are later stages'.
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
        // The arrows only while an own phrase is the place (brief 4.3.12, 7.23): none in stage 1.
        let own = session.ownPhrase != nil
        return PolkaPlaceBlock(place: .bars(name: name, bars: bars), spoken: text.format("polkaPiece.place.spoken", bars),
                               clear: PolkaAction(title: text["polkaPiece.clear"]) { session.score.clearSelection() },
                               previous: own ? PolkaAction(title: text["polkaPiece.previous"], perform: session.previousPlace) : nil,
                               next: own ? PolkaAction(title: text["polkaPiece.next"], perform: session.nextPlace) : nil)
    }

    /// «Повтор», «Такт до места» and «Добавить такт N»: the place's, so they wait for one, and for the sound.
    @ViewBuilder private var placeItems: some View {
        let waits = soundWaits ?? (selection.selection == nil ? text["polkaPiece.choosePlaceFirst"] : nil)
        PolkaShelfItem(icon: .loop, title: text["polkaPiece.repeat"], spoken: text["polkaPiece.repeat.spoken"],
                       selected: session.repeating && selection.selection != nil, unavailable: waits, action: session.toggleRepeat)
        leadBarItem(waits: waits)
        addBarItem(waits: waits)
    }

    /// «Такт до места» (kit «Полка», C-04): a switch, its second line «вкл · с такта 9» or «выкл»; it cannot act where the
    /// place starts the piece (E-leadbar-1). Chosen and shown on only where it sounds a bar.
    private func leadBarItem(waits: String?) -> some View {
        let lead = selection.selection.flatMap { PolkaPieceSession.leadBar(before: $0.firstBar, in: session.player.barBeats) }
        let on = session.leadBar && lead != nil
        let from = lead.map(session.fromBar)
        return PolkaShelfItem(icon: .ctx, title: text["polkaPiece.leadBar"],
                              detail: on ? text.format("polkaPiece.leadBar.on", from ?? "") : text["polkaPiece.leadBar.off"],
                              hint: from.map { text.format("polkaPiece.leadBar.hint", $0) }, toggle: true, selected: on,
                              unavailable: waits ?? (lead == nil ? text["polkaPiece.leadBar.atStart"] : nil), action: session.toggleLeadBar)
    }

    /// «Добавить такт N» (kit «Полка», C-05; brief 4.3.13): one bar at the place's end, its second line what the place
    /// becomes; it cannot act at the piece's end or at the longest place (E-addbar-1, E-addbar-2).
    private func addBarItem(waits: String?) -> some View {
        let growth = selection.selection.flatMap { chosen in
            session.pieceBars.map { PolkaPieceSession.growth(of: chosen.firstBar...chosen.lastBar, lastBar: $0.upperBound) }
        }
        guard waits == nil, let chosen = selection.selection, case .adds(let bar) = growth else {
            let why: String? = switch growth {
            case .atEnd?: text["polkaPiece.atEnd"]
            case .longest?: text.format("polkaPiece.addBar.longest", text.count("polkaPiece.barCount", ScoreSelection.mostBars))
            default: nil
            }
            return PolkaShelfItem(icon: .join, title: text["polkaPiece.addBar"], detail: " ", unavailable: waits ?? why,
                                  action: session.addBar)
        }
        let length = bar - chosen.firstBar + 1
        return PolkaShelfItem(icon: .join, title: text.format("polkaPiece.addBar.n", String(bar)),
                              detail: text.format("polkaPiece.addBar.becomes", text.count("polkaPiece.barCount", length)),
                              hint: addedHint(chosen.firstBar, bar), action: session.addBar)
    }

    /// What the place becomes, for VoiceOver (Andrei's answer 5 of 17.12): «место станет тактами 5–9», from a pickup
    /// «место станет: затакт – такт 9».
    private func addedHint(_ first: Int, _ last: Int) -> String {
        first == 0 ? text.format("polkaPiece.addBar.hintFrom", session.bars(first, last))
            : text.format("polkaPiece.addBar.hint", String(first), String(last))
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
