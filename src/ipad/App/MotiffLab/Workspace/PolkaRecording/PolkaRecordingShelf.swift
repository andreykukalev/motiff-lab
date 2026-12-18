import SwiftUI

/// The shelf of a recording's screen (canvas B-145; kit rules, «Области» and «Компоненты и состояния»): the place block
/// (with no segment where the sound is, «с 0:42», over «запись, 3:18», B-118; then «с 0:12», «конец ещё не задан»; then
/// «0:12–0:26», «отрезок записи», with the cross that takes the segment off), a `ledge-3` divider, Play, «Повтор»
/// (which waits for a segment with both ends), the one button for the segment's edges, «Отсюда» or, in brass while the
/// end is open, «Досюда», and the speed with the pitch kept, as the notes' (PolkaSpeedControl: − and + by 5 %, the
/// number opens the presets and the slider; brief 4.13.10, 7.26). In portrait it is two rows, the speed in the
/// second, with «Отрезки», which opens «Отрезки записи» and is brass with the kit's bar while it is open (B-148),
/// «Звук», which opens «Звук записи» and is brass while it is open (B-147), and «Метка», which puts a mark where the
/// sound is (Andrei's answer 1 of 16 December; kit rules, «Платформа и экран»: nothing goes into «Ещё»). What needs
/// the sound cannot act and says why while the sound is being opened, is not on this iPad or could not be read; «Метка»
/// also when the piece keeps nothing new (opened to read).
struct PolkaRecordingShelf: View {
    @ObservedObject var session: PolkaRecordingSession
    @ObservedObject var tempo: TempoSetting
    let landscape: Bool
    /// The panel open, and what a press of a panel's button does with it.
    let panel: PolkaRecordingScreen.Panel?
    let toggle: (PolkaRecordingScreen.Panel) -> Void

    init(session: PolkaRecordingSession, landscape: Bool, panel: PolkaRecordingScreen.Panel?,
         toggle: @escaping (PolkaRecordingScreen.Panel) -> Void) {
        self.session = session
        tempo = session.player.tempo
        self.landscape = landscape
        self.panel = panel
        self.toggle = toggle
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
                segmentsItem
            }
            Spacer(minLength: 0)
            if landscape {
                soundButton
                markButton
            }
        } second: {
            tempoControl
            segmentsItem
            soundButton
            markButton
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
            PolkaPlaceBlock(place: words.named ? .phrase(name: words.name, bars: words.detail) : .bars(name: words.name, bars: words.detail),
                            spoken: words.spoken, clear: clear)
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

    /// «Отрезки» (B-148): opens «Отрезки записи», or closes it. The list is there to read whatever the sound is.
    private var segmentsItem: some View {
        PolkaShelfItem(icon: .list, title: text["polkaRecording.saved.short"], spoken: text["polkaRecording.saved.spoken"],
                       selected: panel == .segments) { toggle(.segments) }
            .accessibilityIdentifier("ml-recording-segments")
    }

    /// «Звук» (B-147): opens «Звук записи», or closes it.
    private var soundButton: some View {
        PolkaShelfButton(title: text["polkaRecording.sound.short"], spoken: text["polkaRecording.sound.spoken"],
                         prominent: panel == .sound, unavailable: session.soundWaits) { toggle(.sound) }
            .accessibilityIdentifier("ml-recording-sound")
    }

    /// «Метка» (B-145): a mark where the sound is now, while it plays or stands.
    private var markButton: some View {
        PolkaShelfButton(title: text["polkaRecording.mark"], spoken: text["polkaRecording.mark.spoken"],
                         unavailable: session.soundWaits ?? session.keepsNothing, action: session.addMark)
            .accessibilityIdentifier("ml-recording-mark")
    }

    /// The speed, kept as any setting of the sound (RecordingWorkKeeper) within music-core's limits.
    private var tempoControl: some View {
        PolkaSpeedControl(percent: Binding(get: { tempo.percent }, set: { session.settings.set(.speed($0)) }), text: text,
                          caption: text["polkaRecording.speed"], range: session.settings.work?.limits.speeds ?? TempoReading.percentRange,
                          hint: text["polkaRecording.speed.keepsPitch"], unavailable: session.soundWaits)
    }
}
