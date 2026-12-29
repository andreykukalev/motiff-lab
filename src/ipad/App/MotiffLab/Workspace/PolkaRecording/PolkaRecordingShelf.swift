import SwiftUI

/// The shelf of a recording's screen (kit rules, «Полка „Место в центре“», 23.12, and «Запись: отрезок, курсор,
/// скорость»; canvas R-01…R-07): light, with no words, by the same layout as the notes' (PolkaShelfRows) and in its order. On
/// the left the sound, «Повтор» (which waits for a segment with both ends), then, where the notes have the hands,
/// «Отсюда» and «Досюда» as icons in targets of 64 at every width (Andrei's answer 2 of 22.12), «Досюда» lit while the end
/// is open (R-06). In the middle the segment between the arrows to the saved segments before and after, which show no
/// numbers, and with none saved are dimmed and say so (Andrei's answer 4 of 21.12): while its end is open its length and
/// ends as far as it has grown, «5,4 с», «0:41,6–0:47,0», then «13,4 с», «0:12,4–0:25,8», or its own name, with the cross
/// that takes it off; with none «Отрезок не задан». A segment has no settings, so no «^». The metronome is the notes'
/// alone: its place stays empty, so the speed stands where the notes have it, with the pitch kept (PolkaSpeedControl; brief 4.13.10, 7.26). At the side the bookmark, which puts one
/// where the cursor is, «Отрезки», which opens «Отрезки записи» and is lit while it is open (B-148), and «Звук записи»
/// (B-147). What needs the sound cannot act and says why while the sound is being opened, is not on this iPad or could not
/// be read; the bookmark also when the piece keeps nothing new (opened to read).
struct PolkaRecordingShelf: View {
    @ObservedObject var session: PolkaRecordingSession
    @ObservedObject var tempo: TempoSetting
    /// The piece's notes have a phrase with a long name: the middle is as wide as theirs, so nothing moves between the two views.
    let hasLongName: Bool
    /// The panel open, and what a press of a panel's button does with it.
    let panel: PolkaRecordingScreen.Panel?
    let toggle: (PolkaRecordingScreen.Panel) -> Void
    /// Whether the speed's popover is open, kept here, where it stays through a turn of the iPad (E-speed-4).
    @State private var speedOpen = false

    init(session: PolkaRecordingSession, hasLongName: Bool, panel: PolkaRecordingScreen.Panel?,
         toggle: @escaping (PolkaRecordingScreen.Panel) -> Void) {
        self.session = session
        self.hasLongName = hasLongName
        tempo = session.player.tempo
        self.panel = panel
        self.toggle = toggle
    }

    private var text: UIText { session.text }
    private var player: RecordingPlayer { session.player }

    var body: some View {
        PolkaShelfRows {
            soundButton
            Spacer(minLength: 0)
            repeatButton
            Spacer(minLength: 0)
            HStack(spacing: 0) {
                edgeButton(.start)
                Spacer(minLength: 0)
                edgeButton(.end)
            }
            .frame(width: PolkaShelfMeasure.hands)
        } metronome: {
        } middle: {
            PolkaShelfMiddle(hasLongName: hasLongName) {
                arrow(.back, text["polkaRecording.segment.previous"], session.previousSegment)
            } place: {
                place
            } forward: {
                arrow(.forward, text["polkaRecording.segment.next"], session.nextSegment)
            }
        } back: {
        } speed: {
            tempoControl
        } edge: {
            markButton
            segmentsButton
            soundPanelButton
        }
    }

    private var whole: Bool {
        session.wholeSegment != nil
    }

    @ViewBuilder private var place: some View {
        if let waits = session.soundWaits {
            PolkaPlaceBlock(place: .words(waits), spoken: waits, hasLongName: hasLongName)
        } else if session.segmentOpen {
            // It grows behind the cursor (R-06): its words follow the sound as the wave's band does.
            PolkaRecordingFollowing(session: session) { heard in
                if let words = session.placeWords(at: heard) { segmentBlock(words) }
            }
        } else if let words = session.placeWords {
            segmentBlock(words)
        } else {
            let none = text["polkaRecording.segment.unset"]
            PolkaPlaceBlock(place: .words(none), spoken: none, hasLongName: hasLongName)
        }
    }

    private func segmentBlock(_ words: (name: String, detail: String, spoken: String, named: Bool)) -> some View {
        PolkaPlaceBlock(place: words.named ? .phrase(name: words.name, bars: words.detail) : .bars(name: words.name, bars: words.detail),
                        spoken: words.spoken, clear: PolkaAction(title: text["polkaPiece.clear"], perform: session.clearSegment),
                        hasLongName: hasLongName)
    }

    /// An arrow to a saved segment: always there, dimmed with none saved.
    private func arrow(_ way: PolkaShelfArrow.Way, _ title: String, _ go: @escaping () -> Void) -> some View {
        PolkaShelfArrow(way: way, title: title, why: session.savedSegments.isEmpty ? text["polkaRecording.segment.none"] : nil,
                        unavailable: session.soundWaits, action: go)
    }

    private var soundButton: some View {
        let sounding = player.state == .playing
        return PolkaShelfIconButton(icon: sounding ? .pause : .play, title: sounding ? text["polkaPiece.pause"] : session.listenTitle,
                                    selected: sounding, unavailable: session.soundWaits, saysSelected: false, action: session.play)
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
    private func edgeButton(_ edge: RecordingSegment.Edge) -> some View {
        let start = edge == .start
        return PolkaShelfIconButton(icon: start ? .loopin : .loopout,
                                    title: text[start ? "polkaRecording.fromHere" : "polkaRecording.untilHere"],
                                    hint: session.edgeHint(edge, at: player.heard), selected: !start && session.segmentOpen,
                                    unavailable: session.soundWaits, pointerHint: "",
                                    iconSize: PolkaMeasure.iconShelfEdge) { session.markEdge(edge) }
    }

    /// «Отрезки» (B-148): opens «Отрезки записи», or closes it. The list is there to read whatever the sound is.
    private var segmentsButton: some View {
        sideButton(.list, text["polkaRecording.saved.spoken"], selected: panel == .segments) { toggle(.segments) }
            .accessibilityIdentifier("ml-recording-segments")
    }

    /// «Звук записи» (B-147): opens its panel, or closes it.
    private var soundPanelButton: some View {
        sideButton(.wave, text["polkaRecording.sound.spoken"], selected: panel == .sound, unavailable: session.soundWaits) { toggle(.sound) }
            .accessibilityIdentifier("ml-recording-sound")
    }

    /// «Закладка»: a bookmark where the sound is now, while it plays or stands.
    private var markButton: some View {
        sideButton(.bookmark, text["polkaRecording.mark.spoken"], unavailable: session.soundWaits ?? session.keepsNothing, action: session.addMark)
            .accessibilityIdentifier("ml-recording-mark")
    }

    /// One of the three at the shelf's side: quiet until it is lit, as the notes' three, and in their places.
    private func sideButton(_ icon: PolkaIconName, _ title: String, selected: Bool = false, unavailable: String? = nil,
                            action: @escaping () -> Void) -> some View {
        PolkaShelfIconButton(icon: icon, title: title, selected: selected, unavailable: unavailable,
                             size: CGSize(width: PolkaShelfMeasure.edgeWidth, height: PolkaSize.reach),
                             iconSize: PolkaMeasure.iconShelfQuiet, quiet: true, action: action)
    }

    /// The speed, kept as any setting of the sound (RecordingWorkKeeper) within music-core's limits.
    private var tempoControl: some View {
        PolkaSpeedControl(percent: Binding(get: { tempo.percent }, set: { session.settings.set(.speed($0)) }), text: text,
                          range: session.settings.work?.limits.speeds ?? TempoReading.percentRange,
                          hint: text["polkaRecording.speed.keepsPitch"], unavailable: session.soundWaits, isOpen: $speedOpen)
    }
}
