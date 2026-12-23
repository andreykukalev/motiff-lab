import SwiftUI

/// The shelf of a recording's screen (kit rules, «Лист на пюпитре» and «Запись: отрезок, курсор, скорость»; canvas
/// R-01, R-06): light, with no words, in the three groups of every piece screen (PolkaShelfRows). On the left the place
/// block, as wide in every state (with no segment where the sound is, «с 0:42», over «запись, 3:18»; then, while its
/// end is open, its length and ends as far as it has grown, «5,4 с», «0:41,6–0:47,0», R-06; then «13,4 с»,
/// «0:12,4–0:25,8», with the cross that takes the segment off). The centre's set is the notes' with the segment's edges
/// in it: the saved segment before, Play and the saved segment after (the arrows are dimmed with no saved segments and
/// say so, Andrei's answer 4 of 21.12), «Повтор» (which waits for a segment with both ends), «Отсюда» and «Досюда» as
/// icons in targets of 64 at every width (Andrei's answer 2 of 22.12), «Досюда» lit while the end is open (R-06; the order is the kit's of 22.12 and R-01's), and the speed with the
/// pitch kept (PolkaSpeedControl: − and + by 5 %, the number opens the presets and the slider; brief 4.13.10, 7.26). On
/// the right, in the canvas's order of 22.12 (R-01…R-07), the bookmark, which puts one where the cursor is, «Отрезки»,
/// which opens «Отрезки записи» and is lit while it is open (B-148), and «Звук записи» (B-147) (Andrei's answers 1 of
/// 16 December and 5 of 21.12; kit rules, «Платформа и экран»: nothing goes into «Ещё»). In portrait and in half the
/// screen the shelf is two rows, the speed its number alone where «− N +» would make a third (R-07, PolkaShelfLayout).
/// What needs the sound cannot act and says why while the sound is being opened, is not on this iPad or could not be
/// read; the bookmark also when the piece keeps nothing new (opened to read).
struct PolkaRecordingShelf: View {
    @ObservedObject var session: PolkaRecordingSession
    @ObservedObject var tempo: TempoSetting
    /// The panel open, and what a press of a panel's button does with it.
    let panel: PolkaRecordingScreen.Panel?
    let toggle: (PolkaRecordingScreen.Panel) -> Void
    /// Whether the speed's popover is open, kept here, where it stays through a turn of the iPad (E-speed-4).
    @State private var speedOpen = false

    init(session: PolkaRecordingSession, panel: PolkaRecordingScreen.Panel?, toggle: @escaping (PolkaRecordingScreen.Panel) -> Void) {
        self.session = session
        tempo = session.player.tempo
        self.panel = panel
        self.toggle = toggle
    }

    private var text: UIText { session.text }
    private var player: RecordingPlayer { session.player }

    var body: some View {
        PolkaShelfRows(middle: .set, reserve: width) {
            place
        } held: {
        } centre: {
            transport
            repeatButton
            edgeButtons
            tempoControl
        } trailing: {
            HStack(spacing: PolkaSpace.md) {
                markButton
                segmentsButton
                soundButton
            }
        }
    }

    private var whole: Bool {
        session.wholeSegment != nil
    }

    /// The place block's one width (R-01…R-06), so Play and all after it stand still as the place changes.
    private let width = PolkaMeasure.shelfPlaceWidth

    @ViewBuilder private var place: some View {
        let clear = PolkaAction(title: text["polkaPiece.clear"], perform: session.clearSegment)
        if let waits = session.soundWaits {
            PolkaPlaceBlock(place: .empty(hint: waits), spoken: waits, clear: clear, width: width)
        } else if session.segmentOpen {
            // It grows behind the cursor (R-06): its words follow the sound as the wave's band does.
            PolkaRecordingFollowing(session: session) { heard in
                if let words = session.placeWords(at: heard) { segmentBlock(words, clear: clear) }
            }
        } else if let words = session.placeWords {
            segmentBlock(words, clear: clear)
        } else {
            let length = SourceLayers.duration(player.length)
            PolkaRecordingFollowing(session: session) { heard in
                let at = SourceLayers.duration(heard)
                PolkaPlaceBlock(place: .sound(name: text.format("polkaRecording.from", at), detail: text.format("polkaRecording.whole", length)),
                                spoken: text.format("polkaRecording.whole.spoken", at, length), clear: clear, width: width)
            }
        }
    }

    private func segmentBlock(_ words: (name: String, detail: String, spoken: String, named: Bool), clear: PolkaAction) -> some View {
        PolkaPlaceBlock(place: words.named ? .phrase(name: words.name, bars: words.detail) : .bars(name: words.name, bars: words.detail),
                        spoken: words.spoken, clear: clear, width: width)
    }

    /// The saved segment before, Play and the saved segment after: the arrows always there, dimmed with none saved.
    private var transport: some View {
        let none = session.savedSegments.isEmpty
        let why = none ? text["polkaRecording.segment.none"] : ""
        return PolkaShelfTransport(
            previous: .init(title: text["polkaRecording.segment.previous"], hint: why, dimmed: none,
                            unavailable: session.soundWaits, perform: session.previousSegment),
            next: .init(title: text["polkaRecording.segment.next"], hint: why, dimmed: none,
                        unavailable: session.soundWaits, perform: session.nextSegment),
            playing: player.state == .playing, playTitle: playTitle, unavailable: session.soundWaits, play: session.play)
    }

    private var playTitle: String {
        player.state == .playing ? text["polkaPiece.pause"] : session.listenTitle
    }

    private var repeatButton: some View {
        let waits = session.soundWaits ?? PolkaSegmentLacks.words(player.segment, text)
        return PolkaShelfIconButton(icon: .loop, title: text["polkaRecording.repeat.spoken"], selected: whole && player.cycle,
                                    unavailable: waits, action: session.toggleRepeat)
    }

    /// «Отсюда» and «Досюда» (kit rules, «Запись: отрезок, курсор, скорость», 18.12 and 22.12; R-06, R-07): icons alone
    /// in the shelf's target of 64 at every width, their words VoiceOver's and not the pointer's hint, each putting
    /// its edge where the cursor is at any moment; «Досюда» is lit in brass while the segment's end is open and the
    /// segment grows behind the cursor. Their hints say the cursor's time as the shelf is drawn: not made again every
    /// frame while the sound plays (no `PolkaRecordingFollowing`), but with each change the session tells, a few times a
    /// second while VoiceOver, which alone reads them, runs (`publishChange(forVoiceOver:)`).
    private var edgeButtons: some View {
        let heard = player.heard
        return HStack(spacing: 0) {
            edgeButton(.start, heard)
            edgeButton(.end, heard)
        }
    }

    private func edgeButton(_ edge: RecordingSegment.Edge, _ heard: Int) -> some View {
        let start = edge == .start
        return PolkaShelfIconButton(icon: start ? .loopin : .loopout,
                                    title: text[start ? "polkaRecording.fromHere" : "polkaRecording.untilHere"],
                                    hint: session.edgeHint(edge, at: heard), selected: !start && session.segmentOpen,
                                    unavailable: session.soundWaits, pointerHint: "",
                                    iconSize: PolkaMeasure.iconShelfEdge) { session.markEdge(edge) }
    }

    /// «Отрезки» (B-148): opens «Отрезки записи», or closes it. The list is there to read whatever the sound is.
    private var segmentsButton: some View {
        PolkaShelfIconButton(icon: .list, title: text["polkaRecording.saved.spoken"], selected: panel == .segments) {
            toggle(.segments)
        }
        .accessibilityIdentifier("ml-recording-segments")
    }

    /// «Звук записи» (B-147): opens its panel, or closes it.
    private var soundButton: some View {
        PolkaShelfIconButton(icon: .wave, title: text["polkaRecording.sound.spoken"], selected: panel == .sound,
                             unavailable: session.soundWaits) { toggle(.sound) }
            .accessibilityIdentifier("ml-recording-sound")
    }

    /// «Закладка»: a bookmark where the sound is now, while it plays or stands.
    private var markButton: some View {
        PolkaShelfIconButton(icon: .bookmark, title: text["polkaRecording.mark.spoken"],
                             unavailable: session.soundWaits ?? session.keepsNothing, action: session.addMark)
            .accessibilityIdentifier("ml-recording-mark")
    }

    /// The speed, kept as any setting of the sound (RecordingWorkKeeper) within music-core's limits.
    private var tempoControl: some View {
        PolkaSpeedControl(percent: Binding(get: { tempo.percent }, set: { session.settings.set(.speed($0)) }), text: text,
                          range: session.settings.work?.limits.speeds ?? TempoReading.percentRange,
                          hint: text["polkaRecording.speed.keepsPitch"], unavailable: session.soundWaits, isOpen: $speedOpen)
    }
}
