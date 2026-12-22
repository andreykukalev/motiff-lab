import SwiftUI

/// The notes' shelf (kit rules, «Лист на пюпитре»; brief 6.8.4 item 13; canvas PS-01, PS-02, PS-04, P-01): light, with
/// no words. Its centre is the same in every state: the phrase before, Play, the phrase after (PolkaShelfTransport: the
/// arrows choose the neighbouring own phrase, and with no own phrases are dimmed and say so, Andrei's answer 2 of
/// 21.12), «Повтор» (which waits for a place) and the speed (PolkaSpeedControl: its number opens the speed's popover).
/// On the left the place's block, only while a place is chosen, with the cross that takes it off; a touch of the block
/// opens the place's panel (PolkaPlacePanel), a popover from the block in landscape and the screen's panel from the
/// bottom in portrait (`placePanel`, the screen's). «+1 перед местом» and the hand that sounds live in that panel and show
/// on the shelf only while they are on, as chips on the right that open it; after them, while the place's notes are
/// hidden, their hints and «Показать ноты», the metronome's chip while it is on, and «Инструменты»
/// (PolkaPieceShelfTools). While «Ритм без высоты» or «Аккорды по кругу» is on the block says «звучит только ритм»
/// (B-41) or «звучат аккорды» (B-49, PolkaPieceShelfPlace). While the sound loads (B-14) what needs it cannot act and
/// says why; with no place Play plays the piece from the cursor. Right after the place's block, the kit's 20 from its
/// cross, «Метка» (PolkaPieceLabelButton; kit «Метки приёмов», canvas T-01), only while a place is chosen. «Спросить»
/// is a later stage's.
struct PolkaPieceShelf: View {
    /// The most the left group takes: the block at its least, its cross and «Метка» (PolkaShelfLayout).
    static let reserve = 2 * PolkaSize.reach + PolkaMeasure.shelfIconButtonWidth + PolkaPieceLabelButton.width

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
    /// Opens «Свой темп» from the speed's popover.
    let enterOwn: () -> Void
    /// «Назвать» in the place's panel: asks the name of the own phrase or part the place is.
    let name: (PhrasePlace) -> Void
    /// Whether «Метка приёма» is open, and «Найти или написать свою метку», which the screen's dialog takes.
    @Binding var labelPicker: Bool
    let writeLabel: () -> Void
    /// Whether the speed's popover is open, kept here, where it stays through a turn of the iPad (E-speed-4).
    @State private var speedOpen = false

    init(session: PolkaPieceSession, landscape: Bool, placePanel: Binding<Bool>, labelPicker: Binding<Bool>,
         panel: Binding<PolkaPieceScreen.Panel?>, enterOwn: @escaping () -> Void, name: @escaping (PhrasePlace) -> Void,
         writeLabel: @escaping () -> Void) {
        self.session = session
        selection = session.score.selectionModel
        tempo = session.player.tempo
        rhythm = session.tools.rhythm
        self.landscape = landscape
        _placePanel = placePanel
        _labelPicker = labelPicker
        _panel = panel
        self.enterOwn = enterOwn
        self.name = name
        self.writeLabel = writeLabel
    }

    private var text: UIText { session.text }

    var body: some View {
        PolkaShelfRows(reserve: Self.reserve) {
            place
            if selection.selection != nil, let catalogue = session.labels.catalogue {
                PolkaPieceLabelButton(session: session, catalogue: catalogue, open: $labelPicker, write: writeLabel)
            }
        } centre: {
            transport
            repeatButton
            tempoControl
        } trailing: {
            chips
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
            playing: session.playing, playTitle: playTitle, unavailable: session.soundWaits, play: session.play)
    }

    /// «Повтор»: the place's. With no place it is dimmed as the arrows are with no phrases, named «Повтор места.
    /// Место не выбрано», and a touch says so in a notice (kit rules 108, «Стрелки на полке»; canvas B-01, PS-01); it
    /// waits for the sound; in «Крупно» the place always repeats (brief 4.4.10), so there it stands on and says why it
    /// cannot be turned off.
    private var repeatButton: some View {
        let none = selection.selection == nil
        let waits = session.soundWaits ?? (rhythm.open && !none ? text["polkaPiece.large.repeats"] : nil)
        return PolkaShelfIconButton(icon: .loop, title: text[none ? "polkaPiece.repeat.noPlace" : "polkaPiece.repeat.spoken"],
                                    selected: session.repeating && !none, dimmed: none, unavailable: waits,
                                    action: none ? session.tellNoPlace : session.toggleRepeat)
    }

    /// The speed: «70 %»; while the ramp runs VoiceOver reads the tempo it has come to and its target, «75 % → 100».
    /// Set by hand, it ends the ramp (TempoSetting).
    private var tempoControl: some View {
        let ramp = tempo.ramp.map { text.format("polkaPiece.tempo.ramp", String(tempo.percent), String($0.ramp.target)) }
        return PolkaSpeedControl(percent: Binding(get: { tempo.percent }, set: { tempo.percent = $0 }), text: text,
                                 reading: tempo.reading, spoken: ramp, isOpen: $speedOpen) { close in
            PolkaPieceSpeed(session: session) {
                close() // E-speed-5: no popover under the dialog
                enterOwn()
            }
        }
    }

    /// What is on in the place's panel, each a chip that opens it (brief 6.8.4 item 13: on, they show on the shelf; off,
    /// they live only in the panel): «+1 перед местом» while it sounds a bar (VoiceOver: «Такт до места включён»), and
    /// the one hand that sounds.
    @ViewBuilder private var chips: some View {
        if Self.leadBarShown(on: session.leadBar, placeStart: selection.selection?.firstBar, beats: session.player.barBeats) {
            chip(.ctx, text["polkaPiece.leadBar.chip"], pointerHint: text["polkaPiece.leadBar"])
        }
        if let hand = Self.handShown(session.hands, apart: session.handsApart) {
            chip(.hand, text[hand == .left ? "polkaPiece.hands.chip.left" : "polkaPiece.hands.chip.right"])
        }
    }

    /// Whether «+1 перед местом» shows on the shelf: on, with a place that has a bar before it.
    nonisolated static func leadBarShown(on: Bool, placeStart: Int?, beats: BarBeats) -> Bool {
        on && placeStart.flatMap { PolkaPieceSession.leadBar(before: $0, in: beats) } != nil
    }

    /// The hand that shows on the shelf: the one that sounds alone, where the hands can be heard apart; nil for both.
    nonisolated static func handShown(_ hands: PlayerHands, apart: Bool) -> PlayerHands? {
        apart && hands != .both ? hands : nil
    }

    private func chip(_ icon: PolkaIconName, _ title: String, pointerHint: String? = nil) -> some View {
        PolkaShelfIconButton(icon: icon, title: title, hint: text["polkaPiece.place.open"], selected: true, pointerHint: pointerHint,
                             size: CGSize(width: PolkaSize.touchMin, height: PolkaSize.touchMin),
                             iconSize: PolkaMeasure.iconLarge) { placePanel = true }
    }

    private var playTitle: String {
        if session.playing { return text["polkaPiece.pause"] }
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
        let bars = session.placeWords.spoken(chosen.firstBar, chosen.lastBar)
        let words = session.phrases.words(of: chosen, titled: true)
        let sounding = chords.on ? text["polkaPiece.chords.chip"] : rhythm.alone ? text["polkaPiece.rhythm.alone.chip"] : nil
        let place = text.format("polkaPiece.place.spoken", session.phrases.place?.spoken(in: session.player.barBeats, text) ?? bars)
        PolkaPlaceBlock(place: words.own ? .phrase(name: words.name, bars: words.bars) : .bars(name: words.name, bars: words.bars),
                        spoken: [place, sounding].compactMap { $0 }.joined(separator: ", "),
                        clear: PolkaAction(title: text["polkaPiece.clear"]) { session.score.clearSelection() },
                        panel: PolkaAction(title: text["polkaPiece.place.open"], perform: toggle),
                        panelOpen: panelOpen, state: sounding)
    }
}
