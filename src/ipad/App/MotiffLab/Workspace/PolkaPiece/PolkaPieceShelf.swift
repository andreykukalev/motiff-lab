import SwiftUI

/// The notes' shelf (kit rules, «Лист на пюпитре» and «Семь правок», 23.12; brief 6.8.4 item 13; canvas PS-01, PS-02,
/// PS-04, PS-08, P-01): light, with no words. Its set is the same six targets in every state, Play exactly in the middle
/// (PolkaShelfLayout): the phrase before, Play, the phrase after (PolkaShelfTransport: the arrows choose the
/// neighbouring own phrase, and with no own phrases are dimmed and say so), «Повтор» (which waits for a place), the hand
/// that sounds (PolkaPieceHandButton) and the speed (PolkaSpeedControl: its number opens the speed's popover). On the
/// left the place's block, one width whatever it says, only while a place is chosen, with the cross that takes it off; a
/// touch of the block opens the place's panel (PolkaPlacePanel), a popover from the block in landscape and the screen's
/// panel from the bottom in portrait (`placePanel`, the screen's); after it «Метка» (PolkaPieceLabelButton), and in its
/// place, while the place's notes are hidden, their hints (PolkaHiddenShelf). Left of the arrows the two slots of what is on, «+1 перед местом» and the metronome (PolkaPieceShelfSlots); on the right
/// «Инструменты» and «Спросить» (PolkaPieceShelfTools). While «Ритм без высоты» or «Аккорды по кругу» is on the block
/// says «звучит только ритм» (B-41) or «звучат аккорды» (B-49, PolkaPieceShelfPlace). While the sound loads (B-14) what
/// needs it cannot act and says why; with no place Play plays the piece from the cursor.
struct PolkaPieceShelf: View {
    /// The least room the left group needs in any state: the block, its cross and what stands after them.
    static let reserve = PolkaPlaceBlock.notesWidth + PolkaSpace.sm + PolkaSize.reach

    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var tempo: TempoSetting
    /// «Крупно» open: the place always repeats there, so «Повтор» cannot be turned off (`repeatButton`).
    @ObservedObject var rhythm: PolkaRhythmModel
    let landscape: Bool
    /// Whether the place's panel is open.
    @Binding var placePanel: Bool
    /// The screen's open panel, for what opens «Инструменты» and the metronome's panel.
    @Binding var panel: PolkaPieceScreen.Panel?
    /// The take being counted: Play shows Stop meanwhile, and lets it go.
    @ObservedObject var take: TakeRun
    /// Opens «Свой темп» or «Темп пьесы» from the speed's popover.
    let askTempo: (PolkaTempoDialog.Asked) -> Void
    /// «Назвать» in the place's panel: asks the name of the own phrase or part the place is.
    let name: (PhrasePlace) -> Void
    /// Whether «Метка приёма» is open, and «Найти или написать свою метку», which the screen's dialog takes.
    @Binding var labelPicker: Bool
    let writeLabel: () -> Void
    /// Whether the speed's popover is open, kept here, where it stays through a turn of the iPad (E-speed-4).
    @State private var speedOpen = false

    init(session: PolkaPieceSession, landscape: Bool, placePanel: Binding<Bool>, labelPicker: Binding<Bool>,
         panel: Binding<PolkaPieceScreen.Panel?>, askTempo: @escaping (PolkaTempoDialog.Asked) -> Void, name: @escaping (PhrasePlace) -> Void,
         writeLabel: @escaping () -> Void) {
        self.session = session
        selection = session.score.selectionModel
        tempo = session.player.tempo
        rhythm = session.tools.rhythm
        self.landscape = landscape
        _placePanel = placePanel
        _labelPicker = labelPicker
        _panel = panel
        take = session.tools.takes.run
        self.askTempo = askTempo
        self.name = name
        self.writeLabel = writeLabel
    }

    private var text: UIText { session.text }

    var body: some View {
        PolkaShelfRows(middle: .firstGroup, reserve: Self.reserve) {
            place
            if selection.selection != nil { afterPlace }
        } held: {
            PolkaPieceShelfSlots(leadBar: Self.leadBarShown(on: session.leadBar, placeStart: selection.selection?.firstBar,
                                                            beats: session.player.barBeats),
                                 text: text, openPlace: { placePanel = true }, openMetronome: { panel = .metronome })
        } centre: {
            transport
            repeatButton
            HStack(spacing: 0) {
                PolkaPieceHandButton(session: session)
                tempoControl
            }
        } trailing: {
            PolkaPieceShelfTools(hiding: session.tools.hiding, text: text, panel: $panel)
        }
        // «Снять место» is the way back to the clean sheet: the place's panel and «Метка приёма» go with the place.
        .onChange(of: selection.selection == nil) { _, none in
            guard none else { return }
            placePanel = false
            labelPicker = false
        }
    }

    /// The place's block while a place is chosen, named by the own phrase or part it is («тема», «Фраза 2», «Часть
    /// 3б») over its bars, else by its bars alone, «10–13» (`PlaceName`); and where the place's popover opens from in
    /// landscape.
    private var place: some View {
        HStack(spacing: 0) {
            if let chosen = selection.selection {
                PolkaPieceShelfPlace(session: session, rhythm: session.tools.rhythm, chords: session.tools.chords, chosen: chosen,
                                     panelOpen: placePanel, toggle: togglePanel)
            }
        }
        .frame(minHeight: PolkaSize.reach)
        .polkaPopover(isPresented: Binding(get: { placePanel && landscape }, set: { placePanel = $0 }), arrowEdge: .bottom,
                      modal: false) {
            PolkaPlacePanel(session: session, popover: true, name: name) { panel = .metronome }
        }
    }

    /// After the place's block, one target in one place: «Метка», or the hidden notes' hints (PolkaHiddenShelf).
    private var afterPlace: some View {
        PolkaHiddenShelf(hiding: session.tools.hiding, rhythm: rhythm, text: text, soundWaits: session.soundWaits) {
            if let catalogue = session.labels.catalogue {
                PolkaPieceLabelButton(session: session, catalogue: catalogue, open: $labelPicker, write: writeLabel)
            }
        }
        // The kit's 20 from the cross where the shelf has the room, less beside the slots.
        .padding(.leading, PolkaSpace.sm)
        .frame(idealWidth: PolkaSpace.xl + PolkaSize.reach, maxWidth: PolkaSpace.xl + PolkaSize.reach, alignment: .trailing)
    }

    private func togglePanel() {
        if !placePanel { PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame) }
        placePanel.toggle()
    }

    /// The phrase before, Play and the phrase after: the arrows always there, dimmed with no own phrases.
    private var transport: some View {
        let none = session.ownPhrases.isEmpty
        let why = none ? text["polkaPiece.noOwnPhrases"] : ""
        return PolkaShelfTransport(
            previous: .init(title: text["polkaPiece.previous"], hint: why, dimmed: none, perform: session.previousPlace),
            next: .init(title: text["polkaPiece.next"], hint: why, dimmed: none, perform: session.nextPlace),
            playing: sounding, playTitle: playTitle, unavailable: session.soundWaits, play: session.play)
    }

    /// «Повтор»: the place's. With no place it is dimmed as the arrows are with no phrases, named «Повтор места.
    /// Место не выбрано», and a touch opens the strip with what to choose (PolkaNoPlaceOffer; canvas B-01, PS-01, PS-07); it
    /// waits for the sound; in «Крупно» the place always repeats (brief 4.4.10; canvas B-08b), so there it is lit, and
    /// a touch says why it cannot be turned off (`toggleRepeat`), as its hint does.
    private var repeatButton: some View {
        let none = selection.selection == nil
        return PolkaShelfIconButton(icon: .loop, title: text[none ? "polkaPiece.repeat.noPlace" : "polkaPiece.repeat.spoken"],
                                    hint: rhythm.open && !none ? text["polkaPiece.large.repeats"] : "",
                                    selected: session.repeating && !none, dimmed: none, unavailable: session.soundWaits,
                                    action: none ? session.offers.noPlace.ask : session.toggleRepeat)
    }

    /// The speed: «70 %», with «до 100» under it while the ramp has not come to its target. Set by hand, it ends the ramp
    /// (TempoSetting).
    private var tempoControl: some View {
        PolkaSpeedControl(percent: Binding(get: { tempo.percent }, set: { tempo.percent = $0 }), text: text,
                          reading: tempo.reading, target: tempo.ramp.flatMap { $0.nextStep == nil ? nil : $0.ramp.target },
                          own: tempo.reading?.known == true ? PolkaAction(title: text["polkaPiece.speed.own"]) { askTempo(.own) } : nil,
                          isOpen: $speedOpen) { close in
            PolkaPieceSpeed(session: session) {
                close() // E-speed-5: no popover under the dialog
                askTempo(.piece)
            }
        }
    }

    /// Whether Play shows Stop: the notes sound or are counted, or a take is counted.
    private var sounding: Bool { session.playing || take.stage == .counting }

    /// Whether «+1 перед местом» shows on the shelf: on, with a place that has a bar before it.
    nonisolated static func leadBarShown(on: Bool, placeStart: Int?, beats: BarBeats) -> Bool {
        on && placeStart.flatMap { PolkaPieceSession.leadBar(before: $0, in: beats) } != nil
    }

    private var playTitle: String {
        if sounding { return text["polkaPiece.pause"] }
        return text[selection.selection == nil ? "polkaPiece.listenPiece" : "polkaPiece.listenPlace"]
    }
}

/// The chosen place's block on the notes' shelf: its name and bars (`PlaceName`), and while «Аккорды по кругу» or
/// «Ритм без высоты» is on, «звучат аккорды» (canvas B-49) or «звучит только ритм» (B-41) in a plate over the name,
/// which VoiceOver hears after the place; with both on the chords sound (`PlayerSound.request`), so the plate says
/// them. It alone observes the two tools, so the shelf is not drawn again as the round's bar changes.
private struct PolkaPieceShelfPlace: View {
    let session: PolkaPieceSession
    @ObservedObject var rhythm: PolkaRhythmModel
    @ObservedObject var chords: PolkaChordRound
    let chosen: ScoreSelection
    let panelOpen: Bool
    let toggle: () -> Void

    var body: some View {
        let text = session.text
        let bars = session.address(of: chosen).words(text)
        let words = session.phrases.words(of: chosen, titled: true)
        let sounding = chords.on ? text["polkaPiece.chords.chip"] : rhythm.alone ? text["polkaPiece.rhythm.alone.chip"] : nil
        let place = text.format("polkaPiece.place.spoken", session.phrases.place?.spoken(in: session.player.barBeats, text) ?? bars)
        PolkaPlaceBlock(place: words.own ? .phrase(name: words.name, bars: words.bars) : .bars(name: words.name, bars: words.bars),
                        spoken: [place, sounding].compactMap { $0 }.joined(separator: ", "),
                        clear: PolkaAction(title: text["polkaPiece.clear"]) { session.score.clearSelection() },
                        panel: PolkaAction(title: text["polkaPiece.place.open"], perform: toggle),
                        panelOpen: panelOpen, state: sounding, width: PolkaPlaceBlock.notesWidth)
    }
}
