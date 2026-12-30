import SwiftUI

/// The middle of the notes' shelf (kit rules, «Полка „Место в центре“»; canvas NT-01, NT-02, NT-04, PS-07, B-41, B-49): the place
/// between the arrows to the neighbouring pages or own phrases, whichever «Стр. | Фразы» says (PolkaPieceLeafing, PolkaPhraseArrows). A place chosen goes by the own phrase or part it is
/// («тема», «Фраза 2», «Часть 3б») over its bars, else by its bars over «такты» (`PlaceName`), with the flag of its bookmark, «^» to
/// its panel and the cross; none chosen, the own phrase or the line at the cursor stands there dashed and a touch takes it
/// (PolkaPlaceAtCursor), also while the piece sounds, the offer following the sound. As the piece opens as it was left, the middle asks
/// where to begin instead (PolkaWhereToBegin). While «Аккорды по кругу» or «Ритм без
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
    @ObservedObject var bookmarks: ContentsController
    @ObservedObject var asLeft: PolkaPieceAsLeft
    /// The bar that sounds before the place; nil for none.
    let leadBar: Int?
    @Binding var placePanel: Bool
    @Binding var labelling: Bool
    /// «Назвать»: asks the place's name.
    let name: (PolkaPieceDialog) -> Void

    init(session: PolkaPieceSession, leadBar: Int?, placePanel: Binding<Bool>, labelling: Binding<Bool>,
         name: @escaping (PolkaPieceDialog) -> Void) {
        self.session = session
        selection = session.score.selectionModel
        arrows = session.phrases.arrows
        leafing = session.phrases.leafing
        atCursor = session.phrases.atCursor
        rhythm = session.tools.rhythm
        chords = session.tools.chords
        bookmarks = session.phrases.bookmarks.kept
        asLeft = session.offers.asLeft
        self.leadBar = leadBar
        _placePanel = placePanel
        _labelling = labelling
        self.name = name
    }

    private var text: UIText { session.text }
    private var beats: BarBeats { session.player.barBeats }

    var body: some View {
        // The question takes the room of the whole middle, so nothing beside it moves as it goes.
        middle.opacity(asLeft.asking == nil ? 1 : 0)
            .allowsHitTesting(asLeft.asking == nil)
            .accessibilityHidden(asLeft.asking != nil)
            .overlay {
                if let left = asLeft.asking { whereToBegin(left) }
            }
    }

    private func whereToBegin(_ left: PolkaPieceAsLeft.Left) -> some View {
        let chosen = selection.selection
        return PolkaWhereToBegin(left: left, place: chosen.map { session.phrases.words(of: $0, titled: true) }, placeSpoken: chosen.map(heard),
                                 first: beats.at(asLeft.start).map { BarSpan($0.bar, $0.bar).words(text) } ?? "", beats: beats, text: text,
                                 goOn: asLeft.goOn, start: asLeft.toStart)
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private var middle: some View {
        PolkaShelfMiddle {
            arrow(.back)
        } place: {
            place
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

    /// A place as VoiceOver hears it: «Фраза 2, такты 4–8», «трудный поворот, такты 32–34», «такты 10–12».
    private func heard(_ chosen: ScoreSelection) -> String {
        if let own = session.phrases.place { return own.spoken(in: beats, text) }
        return [session.phrases.bookmarks.name(of: chosen), session.address(of: chosen).words(text)].compactMap { $0 }.joined(separator: ", ")
    }

    @ViewBuilder private var place: some View {
        if let chosen = selection.selection {
            let words = session.phrases.words(of: chosen, titled: true)
            let state = chords.on ? text["polkaPiece.chords.chip"] : rhythm.alone ? text["polkaPiece.rhythm.alone.chip"] : nil
            let spoken = text.format("polkaPiece.newPlace", heard(chosen))
            let lead = leadBar.map { session.placeWords.leadBar($0) }
            let under = lead?.shown ?? (words.own ? words.bars : text[chosen.firstBar == chosen.lastBar ? "polkaPiece.place.bar" : "polkaPiece.place.bars"])
            PolkaPlaceBlock(place: words.own ? .phrase(name: words.name, bars: under) : .bars(name: words.name, bars: under),
                            spoken: [spoken, lead?.spoken, state].compactMap { $0 }.joined(separator: ", "),
                            clear: PolkaAction(title: text["polkaPiece.clear"]) { session.score.clearSelection() },
                            flag: flag(chosen, name: words.name),
                            panel: PolkaAction(title: text["polkaPiece.place.open"], perform: togglePanel),
                            panelOpen: placePanel, state: state)
        } else {
            switch atCursor.found {
            case .place(let found):
                offered(found)
            case .nothing where session.score.shown && (session.ready || session.soundFailed):
                let none = text["polkaPiece.strip.noPlace"]
                PolkaPlaceBlock(place: .words(none), spoken: none)
            case .nothing, .reading:
                PolkaPlaceBlock(place: .unknown, spoken: "")
            }
        }
    }

    /// The place's bookmark as the flag shows it and a touch changes it; nil until the piece's bookmarks are read.
    private func flag(_ chosen: ScoreSelection, name: String) -> PolkaPlaceBlock.Flag? {
        guard let shelf = bookmarks.shelf else { return nil }
        let on = !shelf.bookmarks(over: chosen.onset..<chosen.end).isEmpty
        return PolkaPlaceBlock.Flag(on: on, press: PolkaAction(title: text.format(on ? "polkaPiece.bookmark.remove" : "polkaPiece.bookmark.add", name)) {
            PolkaSpeed.untilDrawn(PolkaSpeed.tap)
            Task { await session.phrases.bookmarks.flip(chosen) }
        })
    }

    /// The phrase or the line at the cursor, to take in work: exactly what its words say.
    private func offered(_ found: PolkaPlaceAtCursor.Place) -> some View {
        let name, bars, spoken: String
        let own: Bool
        switch found {
        case .phrase(let phrase):
            (name, bars, own) = (phrase.title(text), phrase.address(in: beats).text, true)
            spoken = phrase.spoken(in: beats, text)
        case .line(let ticks):
            let address = beats.address(of: ticks)
            (name, bars, own) = (text["polkaPiece.line"], address?.text ?? "", false)
            spoken = text.format("polkaPiece.line.spoken", address?.words(text) ?? "")
        }
        return PolkaPlaceBlock(place: .offered(name: name, bars: bars, own: own),
                               spoken: text.format("polkaPiece.place.take", spoken),
                               take: { session.offers.noPlace.choose(found.ticks) })
    }

    private func togglePanel() {
        if !placePanel { PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame) }
        placePanel.toggle()
    }
}

/// The way back's place after the last arrow (kit rules, «Полка»; canvas NE-27): while the place's notes are hidden their hints
/// stand there (PolkaHiddenHintsButton, B-09); else it is empty.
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
