import SwiftUI

/// «Инструменты» (canvas IN-29, IN-32; brief 7.1 rule 18), opened by its icon on the shelf's right: the tools for the chosen
/// place, one row each, and only those that are built (no row for a later stage's tool). «Спрятать ноты»
/// hides the place's notes at once (brief 4.9.1) and the panel stays, its row then «Показать ноты», and under the tools the
/// hints with which hand is hidden (PolkaHiddenHints). «Записать себя», «Ритм», «Аккорды по
/// кругу» and «Помощь в чтении» open their panels in this one's place, as the metronome's row does, last, for the shelf has its button.
/// With no place the row under the header says which line they take, the one with the cursor (PolkaToolsLine), and follows it; a
/// row is pale only where there are no notes to take, or over notes that are not the main ones, and says so beside its name.
struct PolkaToolsPanel: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var hiding: PolkaHiddenNotes
    /// The chords of what sounds: «Аккорды по кругу» is not offered where none could be named (brief 4.4.15).
    @ObservedObject var chords: PolkaChordRound
    @ObservedObject var atCursor: PolkaPlaceAtCursor
    @ObservedObject var line: PolkaToolsLine
    let layout: PolkaPiecePanelLayout
    let close: () -> Void
    /// Opens another panel in this one's place.
    let open: (PolkaPieceScreen.Panel) -> Void

    init(session: PolkaPieceSession, layout: PolkaPiecePanelLayout, close: @escaping () -> Void, open: @escaping (PolkaPieceScreen.Panel) -> Void) {
        self.session = session
        selection = session.score.selectionModel
        hiding = session.tools.hiding
        chords = session.tools.chords
        atCursor = session.phrases.atCursor
        line = session.offers.line
        self.layout = layout
        self.close = close
        self.open = open
    }

    private var text: UIText { session.text }

    /// Why a tool of the place cannot act: none is chosen and there are no notes at the cursor.
    private var waits: String? {
        selection.selection == nil && atCursor.found == .nothing ? text["polkaPiece.tools.needNotes"] : nil
    }

    /// Why one that works in the main notes alone cannot act.
    private var waitsForMain: String? { session.piece.shownOnly ? text["polkaPiece.tools.mainOnly"] : waits }

    /// The chosen place, or the line the tools take, as the row under the header names it.
    private var place: PolkaPanelPlace? {
        if let chosen = selection.selection { return session.toolPlace(chosen, list: true) }
        guard case .place(let found) = atCursor.found, let address = session.player.barBeats.address(of: found.ticks) else { return nil }
        let own: PhrasePlace? = if case .phrase(let own) = found { own } else { nil }
        return PolkaToolsLine.row(own, at: address, list: true, left: false, text)
    }

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.tools"], icon: .tools, place: place, text: text, close: close) {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                PolkaCard {
                    VStack(alignment: .leading, spacing: 0) {
                        hideRow
                        row(text["polkaPiece.takes"], .mic, waitsForMain, id: "ml-tools-takes") { open(.takes) }
                        row(text["polkaPiece.rhythm"], .rhythm, waitsForMain, id: "ml-tools-rhythm") { open(.rhythm) }
                        row(text["polkaPiece.chords"], .loop, waits ?? (chords.noChord ? text["polkaPiece.chords.none"] : nil), id: "ml-tools-chords") { open(.chords) }
                        row(text["polkaPiece.reading"], .read, waitsForMain, id: "ml-tools-reading") { open(.reading) }
                        row(text["polkaPiece.metronome"], .metro, nil, id: "ml-tools-metronome") { open(.metronome) }
                    }
                }
                // A container of its own, else the panel's id takes the place of the rows'.
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("ml-tools-panel")
                if hiding.hidden {
                    PolkaPanelHeading(title: text["polkaPiece.hidden.hints"])
                    PolkaCard {
                        PolkaHiddenHints(hiding: hiding, rhythm: session.tools.rhythm, text: text, soundWaits: session.soundWaits)
                    }
                }
            }
        }
    }

    /// A row under its rule; pale with `why` beside its name where it cannot act.
    @ViewBuilder private func row(_ title: String, _ icon: PolkaIconName, _ why: String?, id: String, action: @escaping () -> Void) -> some View {
        PolkaRule(colour: PolkaColor.hair)
        PolkaMoreItem(title: title, sign: .icon(icon), reason: why, close: {}, action: action)
            .polkaUnavailable(why)
            .accessibilityIdentifier(id)
    }

    /// «Спрятать ноты», «Показать ноты» while they are hidden; open after a try, it hides the same place with the same hands.
    @ViewBuilder private var hideRow: some View {
        if hiding.hidden {
            PolkaMoreItem(title: text["polkaPiece.hidden.show"], sign: .icon(.eye), close: {}, action: hiding.show)
                .accessibilityIdentifier("ml-tools-show")
        } else if hiding.opened {
            PolkaMoreItem(title: text["polkaPiece.hidden.hide"], sign: .icon(.eyeoff), close: {}) { hide(hiding.hideAgain) }
                .accessibilityIdentifier("ml-tools-hide-again")
        } else {
            PolkaMoreItem(title: text["polkaPiece.hidden.hide"], sign: .icon(.eyeoff), reason: waitsForMain, close: {}) {
                Task { if await line.take() { hide(hiding.hide) } }
            }
            .polkaUnavailable(waitsForMain)
            .accessibilityIdentifier("ml-tools-hide")
        }
    }

    /// The place's notes hidden: the window «Падающие ноты» goes first, since the lanes hide no notes yet and hidden notes are
    /// hidden in every view (brief 4.9.1).
    private func hide(_ hides: () -> Void) {
        session.tools.window.leave()
        hides()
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

    /// The same in a tool's panel, or in the tools' `list`, where the line they took by themselves says so (PolkaToolsLine).
    func toolPlace(_ chosen: ScoreSelection, list: Bool = false) -> PolkaPanelPlace {
        let own = score.selectionModel.phrases?.place(selected: chosen.onset..<chosen.end)
        guard score.selectionModel.took(chosen), list || own == nil else { return panelPlace(chosen) }
        return PolkaToolsLine.row(own, at: address(of: chosen), list: list, left: offers.line.left, text)
    }

    /// «Фраза 2» or «Часть 2б» for a place that is the musician's own phrase or part; nil for any other.
    func placeName(_ chosen: ScoreSelection) -> String? {
        score.selectionModel.phrases?.place(selected: chosen.onset..<chosen.end)?.kind(text)
    }
}
