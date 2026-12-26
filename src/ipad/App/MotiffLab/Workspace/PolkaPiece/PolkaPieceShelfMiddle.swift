import SwiftUI

/// The middle of the notes' shelf (kit rules, «Полка „Место в центре“»; canvas PS-01…PS-05, B-41, B-49): the place between
/// the arrows to the neighbouring pages or own phrases, whichever «Стр. | Фразы» says (PolkaPieceLeafing, PolkaPhraseArrows). A place chosen goes by the own phrase or part it is
/// («тема», «Фраза 2», «Часть 3б») over its bars, else by its bars alone (`PlaceName`), with «^» to its panel and the
/// cross; none chosen, the own phrase or the line at the cursor stands there dashed and a touch takes it
/// (PolkaPlaceAtCursor), also while the piece sounds, the offer following the sound. While «Аккорды по кругу» or «Ритм без
/// высоты» is on, «звучат аккорды» or «звучит только ритм» is under the name, which VoiceOver hears after the place; with
/// both on the chords sound (`PlayerSound.request`), so it says them; else, while «+1 перед местом» sounds a bar (`leadBar`), «+1 · с 21.» stands
/// in the bars' place (NE-27…NE-29). It alone observes what follows the cursor, so a
/// phrase passed draws the middle again and not the rest of the shelf. The place's panel (PolkaPlacePanel) opens over it, a
/// popover (`placePanel`, the screen's); so does «Метка приёма» opened from that panel or from a sign's menu (`labelling`).
struct PolkaPieceShelfMiddle: View {
    let session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var arrows: PolkaPhraseArrows
    @ObservedObject var leafing: PolkaPieceLeafing
    @ObservedObject var atCursor: PolkaPlaceAtCursor
    @ObservedObject var rhythm: PolkaRhythmModel
    @ObservedObject var chords: PolkaChordRound
    /// The bar that sounds before the place; nil for none.
    let leadBar: Int?
    @Binding var placePanel: Bool
    @Binding var labelling: Bool
    let name: (PhrasePlace) -> Void

    init(session: PolkaPieceSession, leadBar: Int?, placePanel: Binding<Bool>, labelling: Binding<Bool>,
         name: @escaping (PhrasePlace) -> Void) {
        self.session = session
        selection = session.score.selectionModel
        arrows = session.phrases.arrows
        leafing = session.phrases.leafing
        atCursor = session.phrases.atCursor
        rhythm = session.tools.rhythm
        chords = session.tools.chords
        self.leadBar = leadBar
        _placePanel = placePanel
        _labelling = labelling
        self.name = name
    }

    private var text: UIText { session.text }
    private var beats: BarBeats { session.player.barBeats }

    /// Whether the middle is as wide as a long name of the piece's phrases asks, over its PDF too.
    static func hasLongName(_ selection: SelectionModel, _ text: UIText) -> Bool {
        PolkaPlaceBlock.hasLongName((selection.phrases?.units ?? []).flatMap { unit in
            [PhrasePlace(unit: unit)] + unit.parts.map { PhrasePlace(unit: unit, part: $0) }
        }.map { $0.title(text) })
    }

    var body: some View {
        let hasLongName = Self.hasLongName(selection, text)
        PolkaShelfMiddle(hasLongName: hasLongName) {
            arrow(.back)
        } place: {
            place(hasLongName)
                .polkaPopover(isPresented: Binding(get: { labelling || placePanel }, set: { if !$0 { closeOver() } }),
                              arrowEdge: .bottom, modal: labelling) {
                    if labelling, let catalogue = session.labels.catalogue {
                        PolkaPieceLabelPicker(session: session, catalogue: catalogue)
                    } else {
                        PolkaPlacePanel(session: session, name: name) { labelling = true }
                    }
                }
        } forward: {
            arrow(.forward)
        }
    }

    /// The popover over the place closed.
    private func closeOver() {
        if labelling { labelling = false } else { placePanel = false }
    }

    /// An arrow to the next page or phrase that way; while «Крупно» hides the pages, to the phrase alone.
    @ViewBuilder private func arrow(_ way: PolkaShelfArrow.Way) -> some View {
        if leafing.by == .pages, !rhythm.open {
            toPage(way, way == .back ? leafing.next.back : leafing.next.forward)
        } else if way == .back {
            toPhrase(way, text["polkaPiece.previous"], arrows.before)
        } else {
            toPhrase(way, text["polkaPiece.next"], arrows.after)
        }
    }

    /// An arrow with the number of the page it brings (canvas IN-20), a PDF's words; at an end dimmed, it says there is nothing further.
    /// Pages need no sound, so it waits for none.
    private func toPage(_ way: PolkaShelfArrow.Way, _ page: Int?) -> some View {
        let number = page.map(String.init)
        return PolkaShelfArrow(way: way, title: text[way == .back ? "polkaPdf.back" : "polkaPdf.forward"],
                               leads: number.map { (number: $0, spoken: text.format("polkaPdf.page", $0)) },
                               why: page == nil ? text["polkaPdf.nowhere"] : nil, printed: true, caption: text["polkaPiece.leaf.page"]) {
            if let page { session.turn(toPage: page) }
        }
    }

    /// An arrow with the number of the phrase it leads to; with none to go to it is dimmed and its touch says why. It waits
    /// while the sound loads (B-14), but not for a sound that could not.
    private func toPhrase(_ way: PolkaShelfArrow.Way, _ title: String, _ leads: PolkaPhraseArrows.Leads) -> some View {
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
            let lead = leadBar.map { session.placeWords.leadBar($0) }
            let bars = lead?.shown ?? words.bars
            PolkaPlaceBlock(place: words.own ? .phrase(name: words.name, bars: bars) : .bars(name: words.name, bars: bars),
                            spoken: [spoken, lead?.spoken, state].compactMap { $0 }.joined(separator: ", "),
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

/// The place kept after the last arrow for the way back (kit rules, «Полка»; canvas NE-06): while the place's notes are hidden their hints
/// stand there (PolkaHiddenHintsButton, B-09); else it is empty, and nothing beside it moves.
struct PolkaPieceShelfBack: View {
    let session: PolkaPieceSession
    @ObservedObject private var hiding: PolkaHiddenNotes

    init(session: PolkaPieceSession) {
        self.session = session
        hiding = session.tools.hiding
    }

    var body: some View {
        if hiding.hidden {
            PolkaHiddenHintsButton(hiding: hiding, rhythm: session.tools.rhythm, text: session.text, soundWaits: session.soundWaits)
        }
    }
}
