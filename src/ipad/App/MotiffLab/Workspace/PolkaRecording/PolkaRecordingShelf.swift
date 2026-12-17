import SwiftUI

/// The shelf of a recording's screen (canvas B-145; kit rules, «Области» and «Компоненты и состояния»): the place block
/// (with no segment where the sound is, «с 0:42», over «запись, 3:18», B-118; then «с 0:12», «конец ещё не задан»; then
/// «0:12–0:26», «отрезок записи», with the cross that takes the segment off), a `ledge-3` divider, Play, «Повтор»
/// (which waits for a segment with both ends), the one button for the segment's edges, «Отсюда» or, in brass while the
/// end is open, «Досюда», and the speed, 25 to 150 % with the pitch kept. In portrait it is two rows, the speed in the
/// second, with «Звук», which opens «Звук записи» and is brass while it is open (B-147; kit rules, «Платформа и
/// экран»: nothing goes into «Ещё»). What needs the sound cannot act and says why while the sound is being opened, is
/// not on this iPad or could not be read. «Отрезки» and «Метка» of the canvas come with what they open.
struct PolkaRecordingShelf: View {
    @ObservedObject var session: PolkaRecordingSession
    @ObservedObject var tempo: TempoSetting
    let landscape: Bool
    let soundOpen: Bool
    let toggleSound: () -> Void

    init(session: PolkaRecordingSession, landscape: Bool, soundOpen: Bool, toggleSound: @escaping () -> Void) {
        self.session = session
        tempo = session.player.tempo
        self.landscape = landscape
        self.soundOpen = soundOpen
        self.toggleSound = toggleSound
    }

    private var text: UIText { session.text }
    private var player: RecordingPlayer { session.player }

    var body: some View {
        PolkaShelfRows(landscape: landscape) {
            place
        } first: {
            PolkaPlayButton(playing: player.state == .playing, title: playTitle, unavailable: session.soundWaits,
                            action: session.play)
            repeatItem
            edgeButton
            if landscape {
                tempoControl
                soundButton
            }
            Spacer(minLength: 0)
        } second: {
            tempoControl
            soundButton
        }
    }

    private var whole: Bool {
        session.wholeSegment != nil
    }

    @ViewBuilder private var place: some View {
        let clear = PolkaAction(title: text["polkaPiece.clear"], perform: session.clearSegment)
        if let waits = session.soundWaits {
            PolkaPlaceBlock(place: .empty(hint: waits), spoken: waits, clear: clear)
        } else if let words = session.placeWords {
            PolkaPlaceBlock(place: .bars(name: words.name, bars: words.detail), spoken: words.spoken, clear: clear)
        } else {
            let length = SourceLayers.duration(player.length)
            PolkaRecordingFollowing(session: session) { heard in
                let at = SourceLayers.duration(heard)
                PolkaPlaceBlock(place: .sound(name: text.format("polkaRecording.from", at), detail: text.format("polkaRecording.whole", length)),
                                spoken: text.format("polkaRecording.whole.spoken", at, length), clear: clear)
            }
        }
    }

    private var playTitle: String {
        player.state == .playing ? text["polkaPiece.pause"] : session.listenTitle
    }

    private var repeatItem: some View {
        let waits = session.soundWaits ?? (whole ? nil : text["polkaRecording.repeat.needsSegment"])
        return PolkaShelfItem(icon: .loop, title: text["polkaPiece.repeat"], spoken: text["polkaRecording.repeat.spoken"],
                              selected: whole && player.cycle, unavailable: waits, action: session.toggleRepeat)
    }

    /// «Отсюда», or «Досюда» while the segment waits for its end (B-145): one button, as the canvas draws it.
    private var edgeButton: some View {
        let open = session.segmentOpen
        return PolkaShelfButton(title: text[open ? "polkaRecording.untilHere" : "polkaRecording.fromHere"],
                                spoken: text[open ? "polkaRecording.untilHere.spoken" : "polkaRecording.fromHere.spoken"],
                                prominent: open, unavailable: session.soundWaits, action: session.markEdge)
    }

    /// «Звук» (B-147): opens «Звук записи», or closes it.
    private var soundButton: some View {
        PolkaShelfButton(title: text["polkaRecording.sound.short"], spoken: text["polkaRecording.sound.spoken"],
                         prominent: soundOpen, unavailable: session.soundWaits, action: toggleSound)
            .accessibilityIdentifier("ml-recording-sound")
    }

    private var tempoControl: some View {
        PolkaTempo(tempo: tempo, text: text, caption: text["polkaRecording.speed"], step: session.stepTempo)
            .polkaUnavailable(session.soundWaits)
    }
}
