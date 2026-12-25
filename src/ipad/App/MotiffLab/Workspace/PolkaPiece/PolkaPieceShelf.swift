import SwiftUI

/// The notes' shelf (kit rules, «Полка „Место в центре“», 23.12; Andrei's design of 23.12; canvas PS-01…PS-08, P-01):
/// light, with no words under its icons, the same in every state, laid out by PolkaShelfLayout. On the left the sound, the
/// repeat and the three hands (PolkaPieceHands); in the middle the place between its arrows (PolkaPieceShelfMiddle), and
/// at its left one place for «+1 перед местом», «Метка» or the hidden notes' hints (PolkaPieceShelfSlot); then the
/// metronome and the speed (PolkaSpeedControl: its number opens the speed's popover); at the side «Инструменты» and
/// «Спросить» (PolkaPieceShelfTools). The sound is a tool like the others: silent it has no background, sounding it is
/// filled as the repeat is while it is on. While the sound loads (B-14) what needs it cannot act and says why; with no
/// place it plays the piece from the cursor. Over the notes' PDF (`pages`; PS-12) its middle is the pages in view, with
/// nothing at its left.
struct PolkaPieceShelf: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var tempo: TempoSetting
    /// «Крупно» open: the place always repeats there, so «Повтор» cannot be turned off (`repeatButton`).
    @ObservedObject var rhythm: PolkaRhythmModel
    let landscape: Bool
    /// The pages of the piece's PDF while they are on the screen; nil over the notes.
    let pages: PolkaPdfSession?
    /// Whether the place's panel is open.
    @Binding var placePanel: Bool
    /// The screen's open panel, for what opens «Инструменты» and «Ассистент».
    @Binding var panel: PolkaPieceScreen.Panel?
    /// The take being counted: the sound shows Stop meanwhile, and lets it go.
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

    init(session: PolkaPieceSession, landscape: Bool, pages: PolkaPdfSession? = nil, placePanel: Binding<Bool>, labelPicker: Binding<Bool>,
         panel: Binding<PolkaPieceScreen.Panel?>, askTempo: @escaping (PolkaTempoDialog.Asked) -> Void, name: @escaping (PhrasePlace) -> Void,
         writeLabel: @escaping () -> Void) {
        self.session = session
        selection = session.score.selectionModel
        tempo = session.player.tempo
        rhythm = session.tools.rhythm
        self.landscape = landscape
        self.pages = pages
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
        PolkaShelfRows {
            soundButton
            repeatButton
            PolkaPieceHands(session: session, chords: session.tools.chords)
        } slot: {
            if pages == nil {
                PolkaPieceShelfSlot(session: session, hiding: session.tools.hiding, sounding: sounding, leadBar: leadBarShown,
                                    placed: selection.selection != nil, labelPicker: $labelPicker, writeLabel: writeLabel) { placePanel = true }
            }
        } middle: {
            if let pages {
                PolkaPdfShelfMiddle(session: pages, pdf: pages.pdf)
            } else {
                PolkaPieceShelfMiddle(session: session, landscape: landscape, placePanel: $placePanel, name: name)
            }
        } right: {
            PolkaPieceMetronomeButton(text: text)
            tempoControl
        } edge: {
            PolkaPieceShelfTools(hiding: session.tools.hiding, text: text, panel: $panel)
        }
        // «Снять место» is the way back to the clean sheet: the place's panel and «Метка приёма» go with the place.
        .onChange(of: selection.selection == nil) { _, none in
            guard none else { return }
            placePanel = false
            labelPicker = false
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
    /// waits for the sound; over the PDF the touch says that the place is chosen in the notes. In «Крупно» the place always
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
        if selection.selection != nil { return session.toggleRepeat() }
        if pages == nil { return session.offers.noPlace.ask() }
        session.show(PolkaSessionNotice(text: text["polkaPdf.repeat.inNotes"], offer: .openNotes))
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

    private var leadBarShown: Bool {
        Self.leadBarShown(on: session.leadBar, placeStart: selection.selection?.firstBar, beats: session.player.barBeats)
    }

    /// Whether «+1 перед местом» sounds a bar: on, with a place that has a bar before it.
    nonisolated static func leadBarShown(on: Bool, placeStart: Int?, beats: BarBeats) -> Bool {
        on && placeStart.flatMap { PolkaPieceSession.leadBar(before: $0, in: beats) } != nil
    }

    /// How high the shelf stands on a screen `width` wide at the default text size, one row or two, by the kit's sizes of its
    /// groups: for the page of the larger notes (`PolkaPieceScreen.pageRoom`), which is known before any shelf is drawn.
    nonisolated static func height(width: CGFloat) -> CGFloat {
        func group(_ width: CGFloat) -> CGSize { CGSize(width: width, height: PolkaSize.reach) }
        let hands = CGFloat(PolkaPieceHands.order.count) * PolkaSize.shelfHand
        let sizes = PolkaShelfLayout.Sizes(
            left: group(2 * PolkaSize.reach + 2 * PolkaMeasure.shelfGap + hands), slot: group(PolkaSize.reach),
            middle: { _ in group(2 * PolkaSize.shelfStep + 2 * PolkaSpace.xs + PolkaSize.shelfPlace) },
            right: { _ in group(PolkaSize.reach + 2 * PolkaSize.shelfTempoStep + PolkaSize.shelfTempo) },
            edge: group(2 * PolkaMeasure.shelfEdgeWidth)
        )
        return PolkaShelfLayout.plan(width: width, sizes: sizes).size.height
    }
}

/// The metronome on the notes' shelf (Andrei's design of 23.12; canvas PS-01): a touch turns it on and off at once,
/// with or without a place and while the sound still loads (it clicks on its own); lit while it runs. Its settings are in
/// «Инструменты» (PolkaMetronomePanel). It alone observes the metronome, so the shelf is not drawn again when it changes.
struct PolkaPieceMetronomeButton: View {
    let text: UIText
    @ObservedObject private var metronome = Metronome.shared

    init(text: UIText) {
        self.text = text
    }

    var body: some View {
        PolkaShelfIconButton(icon: .metro, title: text["polkaPiece.metronome"], selected: metronome.running) {
            PolkaSpeed.untilDrawn(PolkaSpeed.tap)
            metronome.toggle()
        }
        .accessibilityIdentifier("ml-metronome")
    }
}
