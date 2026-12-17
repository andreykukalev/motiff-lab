import SwiftUI

/// The shelf of a recording's screen (canvas B-145; kit rules, «Области» and «Компоненты и состояния»): the place block
/// (with no segment where the sound is, «с 0:42», over «запись, 3:18», B-118; then «с 0:12», «конец ещё не задан»; then
/// «0:12–0:26», «отрезок записи», with the cross that takes the segment off), a `ledge-3` divider, Play, «Повтор»
/// (which waits for a segment with both ends), the one button for the segment's edges, «Отсюда» or, in brass while the
/// end is open, «Досюда», and the speed, 25 to 150 % with the pitch kept. In portrait it is two rows, the speed in the
/// second (kit rules, «Платформа и экран»: nothing goes into «Ещё»). What needs the sound cannot act and says why while
/// the sound is being opened, is not on this iPad or could not be read. «Отрезки», «Звук» and «Метка» of the canvas come
/// with what they open.
struct PolkaRecordingShelf: View {
    @ObservedObject var session: PolkaRecordingSession
    @ObservedObject var tempo: TempoSetting
    let landscape: Bool

    init(session: PolkaRecordingSession, landscape: Bool) {
        self.session = session
        tempo = session.player.tempo
        self.landscape = landscape
    }

    private var text: UIText { session.text }
    private var player: RecordingPlayer { session.player }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: PolkaSpace.sm) {
                place
                Rectangle().fill(PolkaColor.ledge3).frame(width: PolkaSize.lineWidth, height: PolkaSize.touchMin)
                    .accessibilityHidden(true)
                PolkaPlayButton(playing: player.state == .playing, title: playTitle, unavailable: session.soundWaits,
                                action: session.play)
                repeatItem
                edgeButton
                if landscape { tempoControl }
                Spacer(minLength: 0)
            }
            .frame(height: landscape ? PolkaSize.shelf : PolkaSize.play)
            if !landscape {
                HStack(spacing: PolkaSpace.sm) {
                    tempoControl
                    Spacer(minLength: 0)
                }
                .frame(height: PolkaSize.play)
            }
        }
        .padding(.horizontal, PolkaSpace.md)
        .frame(height: PolkaPieceShelf.height(landscape: landscape))
        .background(PolkaColor.ledge.ignoresSafeArea(edges: .bottom))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-shelf")
    }

    /// The segment has both its ends: it is what Play plays and «Повтор» repeats.
    private var whole: Bool {
        player.segment?.range != nil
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
        if player.state == .playing { return text["polkaPiece.pause"] }
        return text[whole ? "polkaPiece.listenPlace" : "polkaRecording.listen"]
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

    private var tempoControl: some View {
        PolkaTempo(value: text.format("polkaPiece.percent", String(tempo.percent)), caption: text["polkaRecording.speed"],
                   name: text["polkaPiece.tempo.name"],
                   slower: PolkaAction(title: text["polkaPiece.slower"]) { session.stepTempo(by: -1) },
                   faster: PolkaAction(title: text["polkaPiece.faster"]) { session.stepTempo(by: 1) },
                   canSlow: tempo.percent > TempoReading.percentRange.lowerBound,
                   canSpeed: tempo.percent < TempoReading.percentRange.upperBound)
            .polkaUnavailable(session.soundWaits)
    }
}
