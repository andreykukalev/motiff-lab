import SwiftUI

/// The shelf (kit rules, «Области» and «Компоненты и состояния»: dark, always at the bottom, 72 high, Play 58; canvas B-62
/// to B-66, B-14, P-01) of stage 1: the place's block with the neighbouring stretches, a `ledge-3` divider, Play,
/// «Повтор», «±1 такт», «+ дальше», the tempo (its number opens «Скорость») and, where the piece's hands can be heard
/// apart, which hand sounds. In portrait it has two rows of Play's height (P-01, kit rules «Платформа и экран»: nothing goes
/// into «Ещё»), the hands in the second. While the sound loads (B-14) what needs it cannot act and says why; with no place
/// its block says how to choose one, the place's items say they wait for one, and Play plays the piece from the sound's
/// position. The metronome, the instruments and «Спросить» are later stages'.
struct PolkaPieceShelf: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var tempo: TempoSetting
    let landscape: Bool
    /// Opens «Скорость» (B-65).
    let openSpeed: () -> Void

    init(session: PolkaPieceSession, landscape: Bool, openSpeed: @escaping () -> Void) {
        self.session = session
        selection = session.score.selectionModel
        tempo = session.player.tempo
        self.landscape = landscape
        self.openSpeed = openSpeed
    }

    private var text: UIText { session.text }

    /// The shelf's height: one row of 72 in landscape, two of Play's height with the canvas's margins in portrait (P-01).
    static func height(landscape: Bool) -> CGFloat {
        landscape ? PolkaSize.shelf : PolkaSize.play * 2 + PolkaSpace.xxs + PolkaSpace.xs
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: PolkaSpace.sm) {
                place
                Rectangle().fill(PolkaColor.ledge3).frame(width: PolkaMeasure.lineWidth, height: PolkaSize.touchMin)
                    .accessibilityHidden(true)
                PolkaPlayButton(playing: session.playing, title: playTitle, unavailable: soundWaits, action: session.play)
                placeItems
                if landscape {
                    tempoControl
                    hands
                    Spacer(minLength: 0)
                } else {
                    Spacer(minLength: 0)
                    tempoControl
                }
            }
            .frame(height: landscape ? PolkaSize.shelf : PolkaSize.play)
            if !landscape {
                HStack(spacing: PolkaSpace.sm) {
                    hands
                    Spacer(minLength: 0)
                }
                .frame(height: PolkaSize.play)
            }
        }
        .padding(.horizontal, PolkaSpace.md)
        .padding(.top, landscape ? 0 : PolkaSpace.xxs)
        .padding(.bottom, landscape ? 0 : PolkaSpace.xs)
        .frame(height: Self.height(landscape: landscape))
        .background(PolkaColor.ledge.ignoresSafeArea(edges: .bottom))
        .accessibilityElement(children: .contain)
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

    /// The tempo: «70 %», or while the ramp runs the tempo it has come to and its target, «75 % → 100».
    private var tempoControl: some View {
        let value = tempo.ramp.map { text.format("polkaPiece.tempo.ramp", String(tempo.percent), String($0.ramp.target)) }
            ?? text.format("polkaPiece.percent", String(tempo.percent))
        return PolkaTempo(value: value, caption: text["polkaPiece.tempo"], name: text["polkaPiece.tempo.name"],
                          slower: PolkaAction(title: text["polkaPiece.slower"]) { session.stepTempo(by: -1) },
                          faster: PolkaAction(title: text["polkaPiece.faster"]) { session.stepTempo(by: 1) },
                          canSlow: tempo.percent > TempoReading.percentRange.lowerBound,
                          canSpeed: tempo.percent < TempoReading.percentRange.upperBound,
                          open: PolkaAction(title: text["polkaPiece.speed.open"], perform: openSpeed))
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
