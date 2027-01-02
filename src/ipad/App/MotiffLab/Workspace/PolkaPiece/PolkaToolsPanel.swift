import SwiftUI

/// «Инструменты» (canvas TL-01, IN-29, IN-32; brief 7.1 rule 18), opened by its icon on the shelf's right: a card for each tool that is
/// built, in the musician's order (PolkaToolList), whose settings unfold in it. «Падающие ноты» opens its window; «Спрятать ноты» hides the place's notes at once (brief 4.9.1), and its card is then the way
/// back, with the hand that is hidden. Under the header is
/// what is chosen; with nothing chosen a card says which bars it takes, the line with the cursor (PolkaToolsLine) or the piece from it on. A
/// card is pale only where there are no notes to take, or over notes that are not the main ones, and says so. Over
/// the piece's PDF nothing is unfolded but what acts, and a card touched brings the notes back.
struct PolkaToolsPanel: View {
    let session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var hiding: PolkaHiddenNotes
    /// The chords of what sounds: «Аккорды по кругу» is not offered where none could be named (brief 4.4.15).
    @ObservedObject var chords: PolkaChordRound
    @ObservedObject var atCursor: PolkaPlaceAtCursor
    @ObservedObject var line: PolkaToolsLine
    /// Whether the hints have their place on the shelf.
    @ObservedObject var wayBack: PolkaWayBack
    @ObservedObject var cards: PolkaToolCards
    let layout: PolkaPiecePanelLayout
    let leads: PolkaToolsLeads
    /// The bar with the cursor.
    @State private var bar: Int?
    @Environment(\.polkaPanelLeave) private var leave

    init(session: PolkaPieceSession, cards: PolkaToolCards, layout: PolkaPiecePanelLayout, leads: PolkaToolsLeads) {
        self.session = session
        selection = session.score.selectionModel
        hiding = session.tools.hiding
        chords = session.tools.chords
        atCursor = session.phrases.atCursor
        line = session.offers.line
        wayBack = session.wayBack
        self.cards = cards
        self.layout = layout
        self.leads = leads
    }

    private var text: UIText { session.text }

    var body: some View {
        ScrollViewReader { scroll in
            PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.tools"], icon: .tools, flush: true,
                                row: PolkaToolsPlaceRow(place: selection.chosen.map(session.panelPlace), text: text), text: text, close: leads.close) {
                PolkaToolList(cards: cards, text: text, scroll: scroll) { tool in
                    let look = look(tool)
                    return PolkaToolFace(look: look, detail: detail(tool, look)) { press(tool) }
                } content: { tool in
                    contents(tool, scroll)
                }
                .padding(PolkaSpace.md)
                // A container of its own, else the panel's id takes the place of the cards'.
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("ml-tools-panel")
            } footer: {
                EmptyView()
            }
        }
        .onReceive(session.player.$tick) { tick in
            let now = session.player.barNumber(at: tick)
            if now != bar { bar = now }
        }
    }

    // MARK: - How a card stands

    private func look(_ tool: PolkaTool) -> PolkaToolLook {
        if cards.acting.contains(tool) { return .acting }
        if let why = PolkaToolWaits.why(tool, at: place, shownOnly: session.piece.shownOnly, noChord: chords.noChord) { return .waits(text[why]) }
        if tool == .falling || tool == .harmony { return .leads }
        if tool == .hide { return .does }
        return cards.opened.contains(tool) && !leads.overPdf ? .open : .folded
    }

    private var place: PolkaToolWaits.Place {
        if let chosen = selection.selection { return chosen.noteIds.isEmpty ? .withoutNotes : .withNotes }
        return atCursor.found == .nothing ? .nowhere : .withNotes
    }

    /// The bars a tool takes with no place chosen by the musician (canvas IN-32).
    private func detail(_ tool: PolkaTool, _ look: PolkaToolLook) -> PolkaToolDetail? {
        guard selection.chosen == nil, look != .acting, look.movable else { return nil }
        switch tool {
        case .falling: return session.tools.window.place == nil ? fromBar : takenLine
        case .takes: return bar.map { bar in
            let from = PolkaTakes.atCursor(bar: bar, text)
            return PolkaToolDetail(shown: from.shown, spoken: from.spoken)
        }
        case .hide, .chords, .harmony, .draft, .naming: return takenLine
        case .rhythm, .reading: return nil
        }
    }

    private var fromBar: PolkaToolDetail? {
        bar.map { bar in
            guard bar > 0 else { return PolkaToolDetail(shown: text["polkaPiece.toolsLine.fromPickup"], spoken: text["polkaPiece.toolsLine.fromPickup"]) }
            return PolkaToolDetail(shown: text.format("polkaPiece.toolsLine.from", barsSpan(bar, bar, pickupBeat: nil)),
                                   spoken: text.format("polkaPiece.toolsLine.from.spoken", String(bar)))
        }
    }

    private var takenLine: PolkaToolDetail? {
        let found: Range<Double>? = if case .place(let found) = atCursor.found { found.ticks } else { nil }
        guard let ticks = selection.taken ?? found, let address = session.player.barBeats.address(of: ticks) else { return nil }
        return PolkaToolsLine.detail(selection.phrases?.place(selected: ticks), at: address, left: selection.taken != nil && line.left, text)
    }

    // MARK: - What a touch does

    private func press(_ tool: PolkaTool) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        switch tool {
        case .falling:
            leads.fall(.falling)
            leave?()
        case .hide:
            leads.toNotes()
            Task { if await line.take() { hide() } }
        case .harmony:
            leads.toNotes()
            leads.harmony()
        case .draft where !cards.opened.contains(.draft) && !session.piece.triesChange():
            break
        case .takes, .rhythm, .chords, .reading, .draft, .naming:
            if leads.overPdf {
                leads.toNotes()
                cards.show(tool)
            } else {
                cards.press(tool)
            }
        }
    }

    /// The place's notes hidden, after a try with the same hands; the panel «Падающие ноты» goes first, since the lanes hide no notes yet
    /// and hidden notes are hidden in every view (brief 4.9.1).
    private func hide() {
        session.tools.window.leave()
        if hiding.opened { hiding.hideAgain() } else { hiding.hide() }
    }

    @ViewBuilder private func contents(_ tool: PolkaTool, _ scroll: ScrollViewProxy) -> some View {
        switch tool {
        case .falling, .harmony: EmptyView()
        case .hide: hidden
        case .takes: PolkaTakesContents(session: session)
        case .rhythm:
            PolkaRhythmContents(session: session, soundWaits: session.soundWaits, hands: {
                leads.fall(.hands)
                leave?()
            }, facts: leads.facts)
        case .chords: PolkaChordsContents(session: session, soundWaits: session.soundWaits, correct: leads.chord)
        case .reading: PolkaReadingContents(session: session, cards: cards, scroll: scroll)
        case .draft:
            let place = selection.selection
            if place == nil { PolkaNoPlaceLine(session: session).polkaToolRow() }
            PolkaDraftTakeContents(drafts: session.tools.drafts, piece: session.piece.id, place: place,
                                   name: place.map { session.toolPlace($0).name } ?? "", text: text) {
                cards.press(.draft)
                leads.close()
            }
        case .naming: PolkaNamingContents(session: session, name: leads.name)
        }
    }

    /// The way back from hidden notes, which hand is hidden, where the notes hold the hands apart, and the hints where they have no place on the shelf.
    @ViewBuilder private var hidden: some View {
        PolkaToolAction(title: text["polkaPiece.hidden.show"], icon: .eye, action: hiding.show).accessibilityIdentifier("ml-tools-show")
        if hiding.handsOffered { PolkaHiddenHands(hiding: hiding, text: text).polkaToolRow() }
        if !PolkaPieceShelfBack.offersHints(hidden: hiding.hidden, leadsBack: wayBack.stands) {
            PolkaHiddenHints(hiding: hiding, rhythm: session.tools.rhythm, text: text, soundWaits: session.soundWaits).polkaToolRow()
        }
    }
}

/// Where the cards of «Инструменты» lead out of the panel.
struct PolkaToolsLeads {
    /// The piece's PDF is over its notes.
    let overPdf: Bool
    let toNotes: () -> Void
    /// Opens the panel «Падающие ноты» in one of its views.
    let fall: (PolkaFallingWindow.View) -> Void
    /// Opens «Ритм места» in the panel's place.
    let facts: () -> Void
    /// Opens «Гармония и строение» in the panel's place.
    let harmony: () -> Void
    /// Opens the sheet of a bar's chord in the panel's place.
    let chord: (Int) -> Void
    /// Asks a place its name in the screen's dialog.
    let name: (PolkaPieceDialog) -> Void
    let close: () -> Void
}

/// Why a tool cannot act here.
enum PolkaToolWaits {
    /// The chosen place or the line at the cursor.
    enum Place { case withNotes, withoutNotes, nowhere }

    /// The words' key of the reason; nil where the tool can act. A recording and the falling notes need neither notes nor a place, a name and a note a place alone.
    static func why(_ tool: PolkaTool, at place: Place, shownOnly: Bool, noChord: Bool) -> String? {
        if tool == .falling { return nil }
        if shownOnly, tool != .chords { return "polkaPiece.tools.mainOnly" }
        if place != .withNotes, tool != .takes, tool != .naming || place == .nowhere { return "polkaPiece.tools.needNotes" }
        return tool == .chords && noChord ? "polkaPiece.chords.none" : nil
    }
}

/// The row under the header of «Инструменты»: «Выбрано:» and the musician's place, or that nothing is chosen (canvas TL-01, IN-32): the
/// place on the plate of what is only read, which stays as the cards go under it; with none, the words alone over a rule.
struct PolkaToolsPlaceRow: View {
    private let place: PolkaPanelPlace?
    private let text: UIText

    init(place: PolkaPanelPlace?, text: UIText) {
        var written = place
        // The plate needs no swatch: «Выбрано:» says what it is.
        written?.swatch = false
        self.place = written
        self.text = text
    }

    var body: some View {
        Group {
            if let place {
                HStack(spacing: PolkaSpace.sm) {
                    words("polkaPiece.tools.chosen")
                    PolkaPanelPlaceWords(place: place)
                }
                .polkaPlate()
                .padding([.horizontal, .top], PolkaSpace.md)
            } else {
                words("polkaPiece.tools.nothingChosen")
                    .padding(.horizontal, PolkaSpace.lg)
                    .frame(maxWidth: .infinity, minHeight: PolkaSize.panelContext, alignment: .leading)
                    .overlay(alignment: .bottom) { PolkaRule(colour: PolkaColor.line) }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(place.map { text["polkaPiece.tools.chosen"] + " " + $0.said } ?? text["polkaPiece.tools.nothingChosen"])
        .accessibilityIdentifier("ml-tools-place")
    }

    private func words(_ key: String) -> some View {
        Text(text[key]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
    }
}

extension PolkaPanelPlace {
    /// A place by its name (`PlaceName`), with its bars in words for VoiceOver: an own phrase is «Фраза 2, такты 5–8»,
    /// any other place, whose bars are its name, «такты 10–13».
    init(_ words: PlaceName, spokenBars: String) {
        self.init(name: words.name, handwritten: words.own, bars: words.bars, spoken: words.own ? nil : spokenBars,
                  barsSpoken: words.own ? spokenBars : nil)
    }
}

extension PolkaPieceSession {
    /// The chosen place as a panel's row names it (canvas O-03, B-06, T-01): the musician's own phrase or part in their
    /// hand, «Фраза 2», «Часть 2б», with its bars; any other place by its bars alone, said to VoiceOver in words.
    func panelPlace(_ chosen: ScoreSelection) -> PolkaPanelPlace {
        PolkaPanelPlace(phrases.words(of: chosen, titled: false), spokenBars: address(of: chosen).words(text))
    }

    /// The same in a tool's panel, where a line taken by itself says so (PolkaToolsLine).
    func toolPlace(_ chosen: ScoreSelection) -> PolkaPanelPlace {
        guard score.selectionModel.took(chosen), score.selectionModel.phrases?.place(selected: chosen.onset..<chosen.end) == nil else { return panelPlace(chosen) }
        return PolkaToolsLine.row(at: address(of: chosen), left: offers.line.left, text)
    }

    /// «Фраза 2» or «Часть 2б» for a place that is the musician's own phrase or part; nil for any other.
    func placeName(_ chosen: ScoreSelection) -> String? {
        score.selectionModel.phrases?.place(selected: chosen.onset..<chosen.end)?.kind(text)
    }
}
