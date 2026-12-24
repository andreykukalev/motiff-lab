import SwiftUI

/// The middle of the notes' shelf (kit rules, «Полка „Место в центре“»; canvas PS-01…PS-05, B-41, B-49): the place between
/// the arrows to the neighbouring own phrases (PolkaPhraseArrows). A place chosen goes by the own phrase or part it is
/// («тема», «Фраза 2», «Часть 3б») over its bars, else by its bars alone (`PlaceName`), with «^» to its panel and the
/// cross; none chosen, the own phrase or the line at the cursor stands there dashed and a touch takes it
/// (PolkaPlaceAtCursor), also while the piece sounds, the offer following the sound. While «Аккорды по кругу» or «Ритм без
/// высоты» is on, «звучат аккорды» or «звучит только ритм» is under the name, which VoiceOver hears after the place; with
/// both on the chords sound (`PlayerSound.request`), so it says them. It alone observes what follows the cursor, so a
/// phrase passed draws the middle again and not the rest of the shelf. The place's panel (PolkaPlacePanel) opens over it, a
/// popover in landscape and the screen's panel from the bottom in portrait (`placePanel`, the screen's).
struct PolkaPieceShelfMiddle: View {
    let session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var arrows: PolkaPhraseArrows
    @ObservedObject var atCursor: PolkaPlaceAtCursor
    @ObservedObject var rhythm: PolkaRhythmModel
    @ObservedObject var chords: PolkaChordRound
    let landscape: Bool
    @Binding var placePanel: Bool
    let name: (PhrasePlace) -> Void

    init(session: PolkaPieceSession, landscape: Bool, placePanel: Binding<Bool>, name: @escaping (PhrasePlace) -> Void) {
        self.session = session
        selection = session.score.selectionModel
        arrows = session.phrases.arrows
        atCursor = session.phrases.atCursor
        rhythm = session.tools.rhythm
        chords = session.tools.chords
        self.landscape = landscape
        _placePanel = placePanel
        self.name = name
    }

    private var text: UIText { session.text }
    private var beats: BarBeats { session.player.barBeats }

    var body: some View {
        let hasLongName = PolkaPlaceBlock.hasLongName((selection.phrases?.units ?? []).flatMap { unit in
            [PhrasePlace(unit: unit)] + unit.parts.map { PhrasePlace(unit: unit, part: $0) }
        }.map { $0.title(text) })
        PolkaShelfMiddle(hasLongName: hasLongName) {
            arrow(.back, text["polkaPiece.previous"], arrows.before)
        } place: {
            place(hasLongName)
                .polkaPopover(isPresented: Binding(get: { placePanel && landscape }, set: { placePanel = $0 }), arrowEdge: .bottom,
                              modal: false) {
                    PolkaPlacePanel(session: session, popover: true, name: name)
                }
        } forward: {
            arrow(.forward, text["polkaPiece.next"], arrows.after)
        }
    }

    /// An arrow with the number of the phrase it leads to; with none to go to it is dimmed and its touch says why. It waits
    /// while the sound loads (B-14), but not for a sound that could not.
    private func arrow(_ way: PolkaShelfArrow.Way, _ title: String, _ leads: PolkaPhraseArrows.Leads) -> some View {
        var to: (number: String, spoken: String)?
        var why: String?
        switch leads {
        case .to(let place): to = (place.number, place.spoken(in: beats, text))
        case .nowhere(let reason): why = reason
        }
        return PolkaShelfArrow(way: way, title: title, leads: to, why: why, unavailable: session.soundFailed ? nil : session.soundWaits) {
            arrows.go(after: way == .forward)
        }
    }

    @ViewBuilder private func place(_ hasLongName: Bool) -> some View {
        if let chosen = selection.selection {
            let words = session.phrases.words(of: chosen, titled: true)
            let state = chords.on ? text["polkaPiece.chords.chip"] : rhythm.alone ? text["polkaPiece.rhythm.alone.chip"] : nil
            let spoken = text.format("polkaPiece.place.spoken", session.phrases.place?.spoken(in: beats, text) ?? session.address(of: chosen).words(text))
            PolkaPlaceBlock(place: words.own ? .phrase(name: words.name, bars: words.bars) : .bars(name: words.name, bars: words.bars),
                            spoken: [spoken, state].compactMap { $0 }.joined(separator: ", "),
                            clear: PolkaAction(title: text["polkaPiece.clear"]) { session.score.clearSelection() },
                            panel: PolkaAction(title: text["polkaPiece.place.open"], perform: togglePanel),
                            panelOpen: placePanel, state: state, hasLongName: hasLongName)
        } else {
            switch atCursor.found {
            case .place(let found):
                offered(found, hasLongName)
            case .nothing where session.score.shown && (session.ready || session.soundFailed):
                let none = text["polkaPiece.strip.noPlace"]
                PolkaPlaceBlock(place: .words(none), spoken: none, hasLongName: hasLongName)
            case .nothing, .reading:
                PolkaPlaceBlock(place: .unknown, spoken: "", hasLongName: hasLongName)
            }
        }
    }

    /// The phrase or the line at the cursor, to take in work: exactly what its words say.
    private func offered(_ found: PolkaPlaceAtCursor.Place, _ hasLongName: Bool) -> some View {
        let name, bars, spoken: String
        let own: Bool
        switch found {
        case .phrase(let phrase):
            (name, bars, own) = (phrase.title(text), phrase.address(in: beats).text, true)
            spoken = phrase.spoken(in: beats, text)
        case .line(let ticks):
            let address = beats.address(of: ticks)
            (name, bars, own) = (text.format("polkaPiece.line", address?.text ?? ""), "", false)
            spoken = text.format("polkaPiece.line.spoken", address?.words(text) ?? "")
        }
        return PolkaPlaceBlock(place: .offered(name: name, bars: bars, own: own),
                               spoken: text.format("polkaPiece.place.take", spoken),
                               take: { session.offers.noPlace.choose(found.ticks) }, hasLongName: hasLongName)
    }

    private func togglePanel() {
        if !placePanel { PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame) }
        placePanel.toggle()
    }
}

/// The one place at the left of the first arrow (Andrei, 23.12: «+1 перед местом» and «Метка» share it; canvas PS-01,
/// PS-02, B-09), as wide empty as full, so nothing beside it ever moves: while the place's notes are hidden their hints
/// (PolkaHiddenHintsButton); while the place sounds with the bar before it, «+1 перед местом», whose touch opens the place's
/// panel, where it is turned off; while it is silent, «Метка» (PolkaPieceLabelButton).
struct PolkaPieceShelfSlot: View {
    enum Item: Equatable {
        case hints, leadBar, label
    }

    /// What stands there for a place chosen (`placed`) or none; «Метка» stays while its popover is `open`, which hangs
    /// from it.
    nonisolated static func item(placed: Bool, hidden: Bool, sounding: Bool, leadBar: Bool, open: Bool) -> Item? {
        guard placed else { return nil }
        if hidden { return .hints }
        if open || !sounding { return .label }
        return leadBar ? .leadBar : nil
    }

    let session: PolkaPieceSession
    @ObservedObject var hiding: PolkaHiddenNotes
    let sounding: Bool
    let leadBar: Bool
    let placed: Bool
    @Binding var labelPicker: Bool
    let writeLabel: () -> Void
    let openPlace: () -> Void

    private var text: UIText { session.text }

    var body: some View {
        ZStack {
            switch Self.item(placed: placed, hidden: hiding.hidden, sounding: sounding, leadBar: leadBar, open: labelPicker) {
            case .hints?:
                PolkaHiddenHintsButton(hiding: hiding, rhythm: session.tools.rhythm, text: text, soundWaits: session.soundWaits)
            case .leadBar?:
                PolkaShelfIconButton(icon: .ctx, title: text["polkaPiece.leadBar.chip"], hint: text["polkaPiece.place.open"], selected: true,
                                     pointerHint: text["polkaPiece.leadBar"]) {
                    PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
                    openPlace()
                }
                .accessibilityIdentifier("ml-lead-bar-chip")
            case .label?:
                if let catalogue = session.labels.catalogue {
                    PolkaPieceLabelButton(session: session, catalogue: catalogue, open: $labelPicker, write: writeLabel)
                }
            case nil:
                Color.clear.accessibilityHidden(true)
            }
        }
        .frame(width: PolkaSize.reach, height: PolkaSize.reach)
    }
}
