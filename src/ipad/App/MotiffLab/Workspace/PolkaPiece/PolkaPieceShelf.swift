import SwiftUI

/// The notes' shelf (kit rules, «Полка „Место в центре“»; canvas NE-06, NE-09, NE-19, P-01):
/// light, with no words under its icons, the same in every state, laid out by PolkaShelfLayout. On the left the sound, the
/// repeat and the three hands (PolkaPieceHands), then the metronome with «^» to its settings (PolkaShelfMetronome); in the middle the place
/// between its arrows (PolkaPieceShelfMiddle); after it the way back to the place left, or the hidden notes' hints (PolkaPieceShelfBack), and the speed (PolkaSpeedControl: its
/// number opens the speed's popover); at the side «Падающие ноты», «Инструменты» and «Спросить» (PolkaPieceShelfTools). The sound is a tool like the others: silent it has no background, sounding it is
/// filled as the repeat is while it is on. While the sound loads (B-14) what needs it cannot act and says why; with no
/// place it plays the piece from the cursor. Over the notes' PDF (`pages`; IN-12, IN-14), which is never played, what sounds
/// leaves its place empty, the middle is the pages in view and the metronome's own tempo stands where the speed does.
struct PolkaPieceShelf: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var tempo: TempoSetting
    /// «Крупно» open: the place always repeats there, so «Повтор» cannot be turned off (`repeatButton`).
    @ObservedObject var rhythm: PolkaRhythmModel
    /// The pages of the piece's PDF while they are on the screen; nil over the notes.
    let pages: PolkaPdfSession?
    /// Whether the place's panel is open.
    @Binding var placePanel: Bool
    /// The screen's open panel, for what opens «Инструменты» and «Ассистент».
    @Binding var panel: PolkaOpenPanel
    /// The take being counted: the sound shows Stop meanwhile, and lets it go.
    @ObservedObject var take: TakeRun
    /// Opens «Свой темп» or «Темп пьесы» from the speed's popover.
    let askTempo: (PolkaTempoDialog.Asked) -> Void
    /// «Назвать» in the place's panel: asks the name of the own phrase or part the place is.
    let name: (PhrasePlace) -> Void
    /// Whether «Метка приёма» stands over the place.
    @Binding var labelling: Bool
    /// Whether the speed's popover is open, kept here, where it stays through a turn of the iPad (E-speed-4).
    @State private var speedOpen = false

    init(session: PolkaPieceSession, pages: PolkaPdfSession? = nil, placePanel: Binding<Bool>, labelling: Binding<Bool>,
         panel: Binding<PolkaOpenPanel>, askTempo: @escaping (PolkaTempoDialog.Asked) -> Void, name: @escaping (PhrasePlace) -> Void) {
        self.session = session
        selection = session.score.selectionModel
        tempo = session.player.tempo
        rhythm = session.tools.rhythm
        self.pages = pages
        _placePanel = placePanel
        _labelling = labelling
        _panel = panel
        take = session.tools.takes.run
        self.askTempo = askTempo
        self.name = name
    }

    private var text: UIText { session.text }

    var body: some View {
        PolkaShelfRows {
            if pages == nil {
                soundButton
                Spacer(minLength: 0)
                repeatButton
                Spacer(minLength: 0)
                PolkaPieceHands(session: session, chords: session.tools.chords)
            }
        } metronome: {
            PolkaShelfMetronome(text: text, settingsOpen: panel.shown == .metronome, settings: pressMetronome)
        } middle: {
            if let pages {
                PolkaPdfShelfMiddle(session: pages, pdf: pages.pdf, hasLongName: PolkaPieceShelfMiddle.hasLongName(selection, text))
            } else {
                PolkaPieceShelfMiddle(session: session, leadBar: leadBar, placePanel: $placePanel, labelling: $labelling, name: name)
            }
        } back: {
            if pages == nil { PolkaPieceShelfBack(session: session) }
        } speed: {
            if pages == nil {
                tempoControl
            } else {
                PolkaPdfTempo(text: text, open: pressMetronome)
            }
        } edge: {
            PolkaPieceShelfTools(hiding: session.tools.hiding, text: text, panel: $panel, fallingOpen: rhythm.lanesOpen) {
                pages?.openNotes() // They are of the notes, which come back for them.
                pressFalling()
            }
        }
        // «Снять место» is the way back to the clean sheet: the place's panel and «Метка приёма» go with the place.
        .onChange(of: selection.selection == nil) { _, none in
            guard none else { return }
            placePanel = false
            labelling = false
        }
    }

    /// Whether the sound is on: the notes sound or are counted, or a take is counted.
    private var sounding: Bool { session.playing || take.stage == .counting }

    /// The sound (PS-01, PS-02): play or pause, named by what it does now; it is lit while on, which its name tells.
    private var soundButton: some View {
        let title = sounding ? "polkaPiece.pause" : selection.selection == nil ? "polkaPiece.listenPiece" : "polkaPiece.listenPlace"
        return PolkaShelfIconButton(icon: sounding ? .pause : .play, title: text[title], selected: sounding,
                                    unavailable: session.soundWaits, saysSelected: false, action: session.play)
    }

    /// «Повтор»: the place's. With no place it is dimmed as the arrows are with no phrases, named «Повтор места.
    /// Место не выбрано», and a touch opens the strip with what to choose (PolkaNoPlaceOffer; canvas B-01, PS-01, PS-07); it
    /// waits for the sound. In «Крупно» the place always
    /// repeats (brief 4.4.10; canvas B-08b), so there it is lit, and a touch says why it cannot be turned off
    /// (`toggleRepeat`), as its hint does.
    private var repeatButton: some View {
        let none = selection.selection == nil
        return PolkaShelfIconButton(icon: .loop, title: text[none ? "polkaPiece.repeat.noPlace" : "polkaPiece.repeat.spoken"],
                                    hint: rhythm.open && !none ? text["polkaPiece.large.repeats"] : "",
                                    selected: session.repeating && !none, dimmed: none, unavailable: session.soundWaits,
                                    action: pressRepeat)
    }

    private func pressRepeat() {
        if selection.selection == nil { session.offers.noPlace.ask() } else { session.toggleRepeat() }
    }

    /// The speed: «70 %» over the beat it is heard at, «♪ = 101», or over «до 100 %» while the ramp has not come to its
    /// target. Set by hand, it ends the ramp (TempoSetting).
    private var tempoControl: some View {
        PolkaSpeedControl(percent: Binding(get: { tempo.percent }, set: { tempo.percent = $0 }), text: text,
                          reading: tempo.reading, target: tempo.ramp.flatMap { $0.nextStep == nil ? nil : $0.ramp.target },
                          own: tempo.reading?.known == true ? PolkaAction(title: text["polkaPiece.speed.own"]) { askTempo(.own) } : nil,
                          unavailable: session.soundWaits, isOpen: $speedOpen) { close in
            PolkaPieceSpeed(session: session) {
                close() // E-speed-5: no popover under the dialog
                askTempo(.piece)
            }
        }
    }

    /// «Падающие ноты»: «Крупно» with the lanes on the keyboard, or, open already, back to the pages; with no place the strip says what
    /// to choose first, as «Повтор» does.
    private func pressFalling() {
        if rhythm.lanesOpen {
            rhythm.leave()
        } else if selection.selection == nil {
            session.offers.noPlace.ask()
        } else {
            rhythm.enterLanes(.keyboard)
        }
    }

    private func pressMetronome() {
        if panel.shown != .metronome { PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame) }
        panel.press(.metronome)
    }

    private var leadBar: Int? {
        Self.leadBar(on: session.leadBar, placeStart: selection.selection?.firstBar, beats: session.player.barBeats)
    }

    /// The bar that «+1 перед местом» sounds: while it is on, with a place that has a bar before it; else nil.
    nonisolated static func leadBar(on: Bool, placeStart: Int?, beats: BarBeats) -> Int? {
        on ? placeStart.flatMap { PolkaPieceSession.leadBar(before: $0, in: beats) } : nil
    }
}
