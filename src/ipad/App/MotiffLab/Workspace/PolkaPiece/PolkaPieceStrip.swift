import SwiftUI

/// The notes' whole-piece strip (kit rules, «Лист на пюпитре»; canvas PS-01…PS-03, P-01; brief 6.8.4 item 13), in the
/// shared PolkaStrip. Thin, the map alone: the piece as a `control-border` line to its end with a tick, the musician's
/// own phrases as pencil segments with their numbers and their parts as thin divisions, the place as an `edge` line, the
/// stretch in view and the one red cursor. Open, the same at the same x: the phrases as cells, the place's lit and the
/// one with the cursor outlined in pencil, the stretch in view as a window; after the last boundary the piece is
/// unmarked (`PiecePhrases.unmarked`), the plain line alone to the end, with no number and no words (Andrei's answer
/// of 22.12; brief 4.3.18); over them
/// the place's name and bars and the cursor's bar (or «Вернуться к курсору · такт N» in their place while the cursor
/// is out of sight), the pages in view with the buttons that turn them, and what the phrases offer in the right slot
/// (PolkaPhraseCue: «Выбрать фразу N», «Выбрать часть 3б», «Разделить здесь», «Продолжить с фразы N» with «С
/// начала»). A touch or a drag on the open track scrolls the notes there, to a phrase's start inside a phrase, and
/// lights the phrase under the finger, never the cursor or the place (E-strip-3). The line ends with the pages in
/// view and «Фразы», which opens the phrases' panel (canvas C-07; PolkaPhrasesPanel). «Вся пьеса» comes with its stage.
/// While a label is walked and the place is the walk's (kit «Метки приёмов», «Идти по метке»; canvas T-04;
/// `PolkaPieceLabelsModel.heldWalk`), the line is the label by hand and the place's bars, «К списку» stands before it and
/// the right slot offers «Следующее место с меткой» with where it is, in place of what the phrases offer; no «N из M».
struct PolkaPieceStrip: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var player: Player
    @ObservedObject var selection: SelectionModel
    @ObservedObject var score: ScoreController
    /// Why the strip is open: what it offers follows it (PolkaPhraseCue).
    @ObservedObject var opening: PolkaStripModel
    /// The walk along a label and the place after it.
    @ObservedObject var labels: PolkaPieceLabelsModel
    /// Observed for what the strip offers of the phrases, which follows where it last jumped (`PolkaPiecePhrases.cue`).
    @ObservedObject var ownPhrases: PolkaPiecePhrases
    @ObservedObject private var pageViews = PageViewModel.shared
    /// «Фразы»: opens the panel of the musician's phrases.
    let phrases: () -> Void
    /// The ways out of the piece a label's walk gives: its list, a place of another piece; nil with no library behind.
    let links: PolkaLabelLinks?
    /// The phrase under the finger while it drags along the open track, by its number; nil while none is touched.
    @State private var touched: Int?

    init(session: PolkaPieceSession, links: PolkaLabelLinks? = nil, phrases: @escaping () -> Void) {
        self.session = session
        self.phrases = phrases
        self.links = links
        labels = session.labels
        player = session.player
        selection = session.score.selectionModel
        score = session.score
        opening = session.strip
        ownPhrases = session.phrases
    }

    private var text: UIText { session.text }

    var body: some View {
        let shown = words
        let pages = self.pages
        let walk = links == nil ? nil : session.labels.heldWalk
        let offer = walk == nil ? ownPhrases.cue : nil
        PolkaStrip(model: session.strip, name: text["polkaPiece.strip"], value: shown.spoken(pages: pages?.words ?? ""),
                   hint: text["polkaPiece.strip.open"], close: text["polkaPiece.strip.close"],
                   line: walk.map { PolkaStripLine(name: $0.label, place: shown.line.place) } ?? line(shown.line, offer),
                   leading: walk.map(toList), pages: pages, cue: cue, actions: walk.map(walkActions) ?? actions(offer),
                   last: PolkaStripAction(title: text["polkaPiece.phrases"], symbol: .sign(.phrases), look: .quiet, perform: phrases), step: { later in session.turn(later ? 1 : -1) }) { open in
            GeometryReader { proxy in
                Canvas { context, size in draw(in: &context, size: size, open: open) }
                    .contentShape(Rectangle())
                    .gesture(open ? DragGesture(minimumDistance: 0)
                        .onChanged { drag in go(to: drag.location.x, width: proxy.size.width) }
                        .onEnded { _ in touched = nil } : nil)
            }
        }
        // «Разделить здесь» shows on the sheet where the part's boundary would stand, while the open strip offers it.
        .onChange(of: opening.isOpen ? splitAt(offer) : nil) { _, tick in session.score.phraseSigns.showSplit(at: tick) }
    }

    private func splitAt(_ offer: PolkaPhraseCue?) -> Double? {
        if case .split(_, let tick)? = offer { return tick }
        return nil
    }

    /// The open strip's line: the place by the own phrase or part it is («фраза 5», or its name), its bars and the
    /// cursor's; as the piece opens, the phrase stopped at («фраза 4 · 16–19 · в прошлый раз», canvas F-08).
    private func line(_ line: PolkaStripLine, _ offer: PolkaPhraseCue?) -> PolkaStripLine {
        if case .resume(let stopped)? = offer {
            let bars = stopped.bars(in: player.barBeats)
            return PolkaStripLine(name: stopped.hand(text), place: barsSpan(bars.lowerBound, bars.upperBound, pickupBeat: player.barBeats.pickupBeat),
                                  cursor: text["polkaPiece.lastTime"], placeSpoken: barsText(bars.lowerBound, bars.upperBound, text))
        }
        var named = line
        named.name = ownPhrases.place?.hand(text)
        return named
    }

    /// What the phrases offer in the strip's right slot (PolkaPhraseCue), each with what it does.
    private func actions(_ offer: PolkaPhraseCue?) -> [PolkaStripAction] {
        switch offer {
        case .resume(let stopped)?:
            return [PolkaStripAction(title: text.format("polkaPiece.continueFrom", stopped.number), symbol: .icon(.play), look: .main) { ownPhrases.choose(stopped) },
                    PolkaStripAction(title: text["polkaPiece.fromStart"], look: .quiet, perform: ownPhrases.fromStart)]
        case .choose(let place)?:
            let title = text.format(place.part == nil ? "polkaPiece.choosePhrase" : "polkaPiece.choosePart", place.number)
            let bars = place.bars(in: player.barBeats)
            return [PolkaStripAction(title: title, spoken: text.format("polkaPiece.choose.spoken", title, barsText(bars.lowerBound, bars.upperBound, text)),
                                     symbol: .icon(.phrase)) { ownPhrases.choose(place) }]
        case let .split(place, tick)?:
            return [PolkaStripAction(title: text["polkaPiece.splitHere"],
                                     detail: PolkaPhraseCue.splitWords(place, at: tick, beats: player.barBeats, text: text),
                                     detailSpoken: PolkaPhraseCue.splitWords(place, at: tick, beats: player.barBeats, text: text, spoken: true),
                                     symbol: .sign(.split)) { ownPhrases.split(place, at: tick) }]
        case nil:
            return []
        }
    }

    /// «К списку» of a label's walk: the library's list of the label's places.
    private func toList(_ walk: PolkaLabelWalk) -> PolkaStripAction {
        PolkaStripAction(title: text["polkaPiece.label.toList"], spoken: text.format("polkaPiece.label.toList.spoken", walk.label),
                         symbol: .icon(.left), look: .quiet) { links?.list(walk.label) }
    }

    /// A label's walk in the strip's right slot: «Вернуть прежнее» while there is a place to bring back (kit «Метки
    /// приёмов»; brief 4.11.11: the place opened by a label is a new place), then «Следующее место с меткой» with
    /// where it is («такты 27–30», another piece's title before its bars); no next after the label's last place.
    private func walkActions(_ walk: PolkaLabelWalk) -> [PolkaStripAction] {
        var actions: [PolkaStripAction] = []
        if session.labels.walkBringsBack {
            actions.append(PolkaStripAction(title: text["polkaPiece.label.bringBack"], symbol: .icon(.undo), look: .quiet,
                                            perform: session.labels.bringBackFromWalk))
        }
        if let links, let next = labels.next {
            let bars = next.bars.map { barsText($0.lowerBound, $0.upperBound, text) }
            let at = [next.otherPiece, bars].compactMap { $0 }.joined(separator: " · ")
            actions.append(PolkaStripAction(title: text["polkaPiece.label.next"], detail: at.isEmpty ? nil : at, symbol: .icon(.mtag)) {
                session.labels.walkOn(open: links.open)
            })
        }
        return actions
    }

    /// The words of the strip from the models as they stand: the place (`SelectionModel`), what sounds, the cursor and
    /// the beats (`Player`), the stretch in view and the piece's bars (the session).
    private var words: PolkaStripWords {
        let beats = player.barBeats
        let place = selection.selection
        let sounding = player.selection
        func bars(_ range: Range<Double>) -> ClosedRange<Int>? {
            beats.ends(range).map { $0.first.bar...max($0.last.bar, $0.first.bar) }
        }
        let leads = place.flatMap { place in sounding.flatMap { $0.lowerBound < place.onset ? bars($0) : nil } }
        return PolkaStripWords(place: place.map { $0.firstBar...max($0.lastBar, $0.firstBar) }, sounds: leads,
                               repeating: player.cycle, cursor: .of(player.tick, in: sounding),
                               cursorAt: beats.at(player.tick), inView: session.inView.flatMap(bars),
                               piece: session.pieceBars, pickupBeat: beats.pickupBeat, text: text)
    }

    /// The pages in view (brief 4.2.6; Andrei's answer 6 of 21.12: in the open strip and in VoiceOver), in «По
    /// страницам» with the buttons that turn them, which are what a swipe or a tap at the edge does; none before the
    /// pages are drawn.
    private var pages: PolkaStripPages? {
        let pages = score.pages
        guard pages.count > 0 else { return nil }
        return PolkaStripPages(words: session.pagesInView, turns: pageViews.settings.turning == .pages,
                               previous: PolkaAction(title: text["pageView.previous"]) { session.turn(-1) },
                               next: PolkaAction(title: text["pageView.next"]) { session.turn(1) },
                               hasPrevious: pages.first > 1, hasNext: pages.last < pages.count)
    }

    /// «Вернуться к курсору · 6.1» while the cursor is out of sight (kit rules, «Лист на пюпитре» and «Такты числами»;
    /// brief 6.8.4 item 9; canvas C-07), for VoiceOver «Вернуться к курсору, такт 6, доля 1»: the strip's one action.
    /// While it plays, why the page does not follow the cursor is its hint (B-66).
    private var cue: PolkaStripCue? {
        guard let away = score.playheadAway else { return nil }
        let at = player.barBeats.at(away)
        let why = pageViews.settings.turning == .scroll ? "polkaPiece.scrolledAway" : "polkaPiece.turnedAway"
        return PolkaStripCue(title: at.map { text.format("polkaPiece.backToCursor.bar", $0.text) } ?? text["polkaPiece.backToCursor"],
                             spoken: at.map { text.format("polkaPiece.backToCursor.spoken", $0.words(text)) } ?? text["polkaPiece.backToCursor"],
                             hint: session.playing ? text[why] : "", perform: session.returnToPlay)
    }

    // MARK: - The track

    private var end: Double { max(session.pieceEnd, 1) }

    private func x(_ tick: Double, _ width: CGFloat) -> CGFloat {
        CGFloat(min(max(tick / end, 0), 1)) * width
    }

    /// The stretch across the track, `high` about the line at `y`, never narrower than it is high or than a mark.
    private func band(_ stretch: Range<Double>, y: CGFloat, high: CGFloat, width: CGFloat) -> CGRect {
        let left = x(stretch.lowerBound, width)
        return CGRect(x: left, y: y - high / 2, width: max(x(stretch.upperBound, width) - left, PolkaMeasure.stripPlaceLine), height: high)
    }

    private func draw(in context: inout GraphicsContext, size: CGSize, open: Bool) {
        let width = size.width
        // Thin, the line stands low, the numbers over it (PS-01); open, through the cells' middle (PS-03).
        let y = open ? size.height / 2 : size.height - PolkaSpace.sm - PolkaSpace.xxs
        let mark = PolkaMeasure.stripMark
        var line = Path()
        line.move(to: CGPoint(x: 0, y: y))
        line.addLine(to: CGPoint(x: width, y: y))
        line.move(to: CGPoint(x: width, y: y - mark / 2))
        line.addLine(to: CGPoint(x: width, y: y + mark / 2))
        context.stroke(line, with: .color(PolkaColor.controlBorder), lineWidth: PolkaMeasure.controlBorderWidth)
        let place = selection.selection.map { $0.onset..<$0.end }
        let units = selection.phrases?.units ?? []
        let phrases = units.map { $0.selectableOnset..<$0.selectableEnd }
        if open {
            if let view = session.inView {
                let window = Path(roundedRect: band(view, y: y, high: PolkaMeasure.stripCell + PolkaSpace.sm, width: width), cornerRadius: PolkaRadius.xs)
                context.fill(window, with: .color(PolkaColor.viewportFill))
                context.stroke(window, with: .color(PolkaColor.controlBorder), lineWidth: PolkaMeasure.controlBorderWidth)
            }
            for (unit, phrase) in zip(units, phrases) {
                let look: Cell = phrase == place || unit.number == touched ? .chosen : phrase.contains(player.tick) ? .cursor : .plain
                cell(phrase, number: unit.number, look: look, y: y, width: width, in: &context)
                divisions(unit, y: y, high: PolkaMeasure.stripCell, width: width, in: &context)
            }
            if let place, !phrases.contains(place) { cell(place, number: nil, look: .chosen, y: y, width: width, in: &context) }
        } else {
            for (unit, phrase) in zip(units, phrases) {
                let span = band(phrase, y: y, high: PolkaMeasure.stripPhraseLine, width: width)
                stroke(span, PolkaColor.pencil, in: &context)
                divisions(unit, y: y, high: PolkaMeasure.stripMark, width: width, in: &context)
                context.draw(number(unit.number, PolkaMeasure.stripNumber), at: CGPoint(x: span.midX, y: y - PolkaSpace.xs), anchor: .bottom)
            }
            if let place { stroke(band(place, y: y, high: PolkaMeasure.stripPlaceLine, width: width), PolkaColor.edge, in: &context) }
            if let view = session.inView {
                let window = band(view, y: y, high: PolkaMeasure.stripPlaceLine, width: width)
                context.fill(Path(roundedRect: window, cornerRadius: window.height / 2), with: .color(PolkaColor.viewportFill))
            }
        }
        // The cursor whole at the piece's ends too, where half of it would fall off the track.
        let half = PolkaMeasure.soundLine / 2
        let at = min(max(x(player.tick, width), half), width - half)
        let reach = open ? size.height / 2 - PolkaSpace.xxs : mark / 2
        var cursor = Path()
        cursor.move(to: CGPoint(x: at, y: y - reach))
        cursor.addLine(to: CGPoint(x: at, y: y + reach))
        context.stroke(cursor, with: .color(PolkaColor.playhead), style: StrokeStyle(lineWidth: PolkaMeasure.soundLine, lineCap: .round))
    }

    /// A stretch of the thin strip as a line with round ends, as thick as `span` is high, inside its ends.
    private func stroke(_ span: CGRect, _ colour: Color, in context: inout GraphicsContext) {
        var line = Path()
        line.move(to: CGPoint(x: span.minX + span.height / 2, y: span.midY))
        line.addLine(to: CGPoint(x: max(span.maxX - span.height / 2, span.minX + span.height / 2), y: span.midY))
        context.stroke(line, with: .color(colour), style: StrokeStyle(lineWidth: span.height, lineCap: .round))
    }

    /// How a cell of the open strip looks: a phrase's, the one with the cursor (outlined in pencil, kit «Знак своей
    /// фразы»), or the place's and the one under the finger (lit as the place is in the notes).
    private enum Cell { case plain, cursor, chosen }

    /// A phrase's cell in the open strip (`strip-cell` high, on `paper` in a pencil frame, its number by hand), or the
    /// place's: `band` in an `edge` frame.
    private func cell(_ stretch: Range<Double>, number: Int?, look: Cell, y: CGFloat, width: CGFloat, in context: inout GraphicsContext) {
        let frame = band(stretch, y: y, high: PolkaMeasure.stripCell, width: width).insetBy(dx: PolkaSpace.xxs / 2, dy: 0)
        let shape = Path(roundedRect: frame, cornerRadius: PolkaRadius.xs)
        if number != nil { context.fill(shape, with: .color(PolkaColor.paper)) }
        if look == .chosen { context.fill(shape, with: .color(PolkaColor.band)) }
        let line = look == .chosen ? PolkaMeasure.stripCellChosen : look == .cursor ? PolkaMeasure.stripCellCursor : PolkaMeasure.controlBorderWidth
        context.stroke(shape, with: .color(look == .chosen ? PolkaColor.edge : PolkaColor.pencil), lineWidth: line)
        if let number { context.draw(self.number(number, PolkaMeasure.stripCellNumber), at: CGPoint(x: frame.midX, y: frame.midY)) }
    }

    /// A phrase's parts as thin pencil divisions inside its stretch (kit «Части фразы»), `high` about the line at `y`.
    private func divisions(_ unit: PhraseUnit, y: CGFloat, high: CGFloat, width: CGFloat, in context: inout GraphicsContext) {
        var lines = Path()
        for part in unit.parts.dropFirst() {
            lines.move(to: CGPoint(x: x(part.onset, width), y: y - high / 2))
            lines.addLine(to: CGPoint(x: x(part.onset, width), y: y + high / 2))
        }
        context.stroke(lines, with: .color(PolkaColor.pencil), lineWidth: PolkaMeasure.stripPartLine)
    }

    /// A phrase's number in the musician's hand, at the size the strip draws it whatever the system's text size.
    private func number(_ number: Int, _ size: CGFloat) -> Text {
        Text(String(number)).font(PolkaType.handMark.sized(size).fixedFont).foregroundStyle(PolkaColor.pencil)
    }

    /// A touch on the open track: the notes go to that place in the piece, to the start of the own phrase it is in,
    /// which is lit while the finger is on it; the cursor and the place stay (kit «Правило состояния»: «Прокрутка и
    /// полоса пьесы курсор и место не трогают»).
    private func go(to location: CGFloat, width: CGFloat) {
        guard width > 0 else { return }
        let tick = Double(min(max(location / width, 0), 1)) * end
        let under = selection.phrases?.unit(at: tick)
        if touched != under?.number { touched = under?.number }
        session.jump(to: under?.selectableOnset ?? tick)
    }
}
