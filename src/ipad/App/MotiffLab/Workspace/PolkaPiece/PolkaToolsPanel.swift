import SwiftUI

/// «Инструменты» (canvas B-06; brief 7.1 rule 18), opened by its icon on the shelf's right: the tools for the chosen
/// place, one row each, and only those that are built (no row for a later stage's tool): «Полосы на клавиатуре», which
/// opens «Крупно» with the place's lanes (B-08) and so waits for a place; «Ритм», which opens its panel in this one's
/// place (B-41); the metronome's row, which needs no place (brief 4.4.8) and opens its panel likewise. «Спрятать ноты»
/// hides the place's notes at once (brief 4.9.1) and the panel stays, its row then «Показать ноты» (after the check,
/// «Спрятать снова») with, under it, which hand is hidden where the notes hold the hands apart; «Записать себя» opens
/// the takes' panel in this one's place (PolkaTakesPanel); «Аккорды по кругу» opens its panel likewise
/// (PolkaChordsPanel, B-49). Those three need a place: with none they cannot act, and the panel's first line says so
/// with the way to choose one (PolkaNoPlaceLine; brief 7.1 rule 19). «Помощь в чтении» opens its panel in this one's
/// place (PolkaReadingPanel, B-22), whose rows say what they need. With a place its row under the header names it.
struct PolkaToolsPanel: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var hiding: PolkaHiddenNotes
    /// The chords of what sounds: «Аккорды по кругу» is not offered where none could be named (brief 4.4.15).
    @ObservedObject var chords: PolkaChordRound
    let layout: PolkaPiecePanelLayout
    let close: () -> Void
    let resize: (PolkaPanelHeight) -> Void
    /// Opens another panel in this one's place.
    let open: (PolkaPieceScreen.Panel) -> Void

    init(session: PolkaPieceSession, layout: PolkaPiecePanelLayout, close: @escaping () -> Void,
         resize: @escaping (PolkaPanelHeight) -> Void, open: @escaping (PolkaPieceScreen.Panel) -> Void) {
        self.session = session
        selection = session.score.selectionModel
        hiding = session.tools.hiding
        chords = session.tools.chords
        self.layout = layout
        self.close = close
        self.resize = resize
        self.open = open
    }

    private var text: UIText { session.text }

    /// Why a tool of the place cannot act: there is no place.
    private var waits: String? { PolkaNoPlaceLine.waits(selection.selection, text) }

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.tools"], icon: .tools,
                            place: selection.selection.map { session.panelPlace($0) }, text: text,
                            close: close, resize: resize) {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                if selection.selection == nil { PolkaNoPlaceLine(session: session) }
                rows
            }
            // A container of its own, else the panel's id takes the place of the rows' and the line's (`ml-no-place`).
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("ml-tools-panel")
        }
    }

    private var rows: some View {
        PolkaCard {
            VStack(alignment: .leading, spacing: 0) {
                PolkaMoreItem(title: text["polkaPiece.lanes"], sign: .icon(.keys), close: close) { session.tools.rhythm.enterLanes(.keyboard) }
                    .polkaUnavailable(waits)
                PolkaRule(colour: PolkaColor.hair)
                PolkaMoreItem(title: text["polkaPiece.rhythm"], sign: .icon(.rhythm), close: {}) { open(.rhythm) }
                PolkaRule(colour: PolkaColor.hair)
                PolkaMoreItem(title: text["polkaPiece.metronome"], sign: .icon(.metro), close: {}) { open(.metronome) }
                PolkaRule(colour: PolkaColor.hair)
                hideRow
                if hiding.hidden, hiding.handsOffered { handsRow }
                PolkaRule(colour: PolkaColor.hair)
                PolkaMoreItem(title: text["polkaPiece.takes"], sign: .icon(.mic), close: {}) { open(.takes) }
                    .polkaUnavailable(waits)
                    .accessibilityIdentifier("ml-tools-takes")
                PolkaRule(colour: PolkaColor.hair)
                PolkaMoreItem(title: text["polkaPiece.chords"], sign: .icon(.loop), close: {}) { open(.chords) }
                    .polkaUnavailable(waits ?? (chords.noChord ? text["polkaPiece.chords.none"] : nil))
                    .accessibilityIdentifier("ml-tools-chords")
                PolkaRule(colour: PolkaColor.hair)
                PolkaMoreItem(title: text["polkaPiece.reading"], sign: .icon(.read), close: {}) { open(.reading) }
                    .accessibilityIdentifier("ml-tools-reading")
            }
        }
    }

    /// «Спрятать ноты», and while they are hidden or open after a try, the way back in the same row.
    @ViewBuilder private var hideRow: some View {
        if hiding.hidden {
            PolkaMoreItem(title: text["polkaPiece.hidden.show"], sign: .icon(.eye), close: {}, action: hiding.show)
                .accessibilityIdentifier("ml-tools-show")
        } else if hiding.opened {
            PolkaMoreItem(title: text["polkaPiece.hidden.again"], sign: .icon(.eyeoff), close: {}, action: hiding.hideAgain)
                .accessibilityIdentifier("ml-tools-hide-again")
        } else {
            PolkaMoreItem(title: text["polkaPiece.hidden.hide"], sign: .icon(.eyeoff), close: {}, action: hide)
                .polkaUnavailable(waits)
                .accessibilityIdentifier("ml-tools-hide")
        }
    }

    /// «Спрятать ноты»: from the lanes «Крупно» goes to the notes large first, since the roll hides no notes yet and
    /// hidden notes are hidden in every view (brief 4.9.1).
    private func hide() {
        if session.tools.rhythm.open, session.tools.rhythm.large == .lanes { session.tools.rhythm.enter(.notes) }
        hiding.hide()
    }

    /// Which hand is hidden (brief 4.9.1: both, or one), as the place's panel chooses the hand that sounds.
    private var handsRow: some View {
        PolkaSegments(name: text["polkaPiece.hidden.hands"], options: [
            PolkaOption(value: PlayerHands.left, title: text["polkaPiece.hands.left"]),
            PolkaOption(value: PlayerHands.both, title: text["polkaPiece.hands.both"]),
            PolkaOption(value: PlayerHands.right, title: text["polkaPiece.hands.right"]),
        ], selection: Binding(get: { hiding.closed.hands }, set: { hiding.setHands($0) }))
        .padding(.horizontal, PolkaSpace.sm)
        .padding(.bottom, PolkaSpace.md)
        .accessibilityIdentifier("ml-tools-hidden-hands")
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
        PolkaPanelPlace(phrases.words(of: chosen, titled: false), spokenBars: placeWords.spoken(chosen.firstBar, chosen.lastBar))
    }

    /// «Фраза 2» or «Часть 2б» for a place that is the musician's own phrase or part; nil for any other.
    func placeName(_ chosen: ScoreSelection) -> String? {
        score.selectionModel.phrases?.place(selected: chosen.onset..<chosen.end)?.kind(text)
    }
}
