import SwiftUI

/// «Инструменты» (canvas B-06; brief 7.1 rule 18), opened by its icon on the shelf's right: the tools for the chosen
/// place, one row each, and only those that are built (no row for a later stage's tool): «Полосы на клавиатуре», which
/// opens «Крупно» with the place's lanes (B-08) and so waits for a place; «Ритм», which opens its panel in this one's
/// place (B-41); the metronome's row, which needs no place (brief 4.4.8) and opens its panel likewise. «Спрятать ноты»
/// hides the place's notes at once (brief 4.9.1) and the panel stays, its row then «Показать ноты» (after the check,
/// «Спрятать снова») with, under it, which hand is hidden where the notes hold the hands apart; «Записать себя» opens
/// the takes' panel in this one's place (PolkaTakesPanel). Those two need a place: with none they cannot act and say
/// what to do. With a place its row under the header names it.
struct PolkaToolsPanel: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var hiding: PolkaHiddenNotes
    let layout: PolkaPiecePanelLayout
    let close: () -> Void
    let resize: (PolkaPanelHeight) -> Void
    /// Opens another panel in this one's place.
    let open: (PolkaPieceScreen.Panel) -> Void

    init(session: PolkaPieceSession, layout: PolkaPiecePanelLayout, close: @escaping () -> Void,
         resize: @escaping (PolkaPanelHeight) -> Void, open: @escaping (PolkaPieceScreen.Panel) -> Void) {
        self.session = session
        selection = session.score.selectionModel
        hiding = session.hiding
        self.layout = layout
        self.close = close
        self.resize = resize
        self.open = open
    }

    private var text: UIText { session.text }

    /// Why a tool of the place cannot act: there is no place.
    private var waits: String? {
        selection.selection == nil ? text["polkaPiece.choosePlaceFirst"] : nil
    }

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.tools"], icon: .tools,
                            place: selection.selection.map { session.panelPlace($0) }, text: text,
                            close: close, resize: resize) {
            PolkaCard {
                VStack(alignment: .leading, spacing: 0) {
                    PolkaMoreItem(title: text["polkaPiece.lanes"], sign: .icon(.keys), close: close) { session.rhythm.enterLanes(.keyboard) }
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
                }
            }
            .accessibilityIdentifier("ml-tools-panel")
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
        if session.rhythm.open, session.rhythm.large == .lanes { session.rhythm.enter(.notes) }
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

extension PolkaPieceSession {
    /// The chosen place as a panel's row names it (canvas O-03, B-06): the musician's own phrase or part in their hand,
    /// «Фраза 2», «Часть 2б»; any other place by its bars' count, as the shelf's block does.
    func panelPlace(_ chosen: ScoreSelection) -> PolkaPanelPlace {
        let bars = barsText(chosen.firstBar, chosen.lastBar, text, short: true)
        guard let own = placeName(chosen) else {
            return PolkaPanelPlace(name: text.count("polkaPiece.barCount", chosen.lastBar - chosen.firstBar + 1), handwritten: false, bars: bars)
        }
        return PolkaPanelPlace(name: own, handwritten: true, bars: bars)
    }

    /// «Фраза 2» or «Часть 2б» for a place that is the musician's own phrase or part; nil for any other.
    func placeName(_ chosen: ScoreSelection) -> String? {
        PolkaHiddenNotes.ownName(of: chosen, in: score.selectionModel.phrases).map {
            text.format($0.contains(where: \.isLetter) ? "polkaPiece.place.part" : "polkaPiece.place.phrase", $0)
        }
    }
}

extension PolkaPieceSession {
    /// Stage 3's tools wired to the piece. Once, from `wire`: the hidden notes follow the place and sight-reading; the
    /// takes follow the place, stop the notes' sound while one is recorded or heard, and stop when the notes play.
    func wireTools() {
        hiding.wire(piece: piece)
        takes.wire(piece: piece, score: score)
        takes.stopNotes = { [weak self] in self?.stopSound() }
        takes.playPlace = { [weak self] in self?.playPlaceFromStart() }
        player.$state.removeDuplicates().filter { $0 == .playing }
            .sink { [weak self] _ in self?.takes.notesPlay() }.store(in: &following)
    }

    /// The chosen place's notes from its start, after a take («Сравнить со звуком нот»): the cursor goes to the start
    /// of what sounds and Play is pressed. Nothing while the sound waits or already plays.
    private func playPlaceFromStart() {
        guard soundWaits == nil, player.state == .stopped, let sounds = whatSounds else { return }
        player.apply(.place(sounds.lowerBound))
        play()
    }
}
