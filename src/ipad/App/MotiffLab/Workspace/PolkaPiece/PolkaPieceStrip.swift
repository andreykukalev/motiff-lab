import SwiftUI

/// The notes' whole-piece strip (kit rules, «Лист на пюпитре»; canvas PS-01…PS-03, P-01; brief 6.8.4 item 13), in the
/// shared PolkaStrip. Thin, the map alone: the piece as a `control-border` line to its end with a tick, the musician's
/// own phrases as pencil segments with their numbers, the place as an `edge` line, the stretch in view and the one red
/// cursor. Open, the same at the same x: the phrases as cells with the place's lit, the stretch in view as a window; over
/// them the place's bars and the cursor's bar, the pages in view with the buttons that turn them, and «Вернуться к
/// курсору · такт N» while the cursor is out of sight. A touch or a drag on the open track scrolls the notes there, to a
/// phrase's start inside a phrase, never the cursor or the place (E-strip-3). The own phrases are the session's
/// (`ownPhrases`, which the phrases' stage rewires); «Выбрать фразу N», «Разделить здесь», «Продолжить с фразы N»,
/// «Фразы» and «Вся пьеса» come with their stages.
struct PolkaPieceStrip: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var player: Player
    @ObservedObject var selection: SelectionModel
    @ObservedObject var score: ScoreController
    @ObservedObject private var pageViews = PageViewModel.shared

    init(session: PolkaPieceSession) {
        self.session = session
        player = session.player
        selection = session.score.selectionModel
        score = session.score
    }

    private var text: UIText { session.text }

    var body: some View {
        let shown = words
        let pages = self.pages
        PolkaStrip(model: session.strip, name: text["polkaPiece.strip"], value: shown.spoken(pages: pages?.words ?? ""),
                   hint: text["polkaPiece.strip.open"], close: text["polkaPiece.strip.close"], line: shown.line,
                   pages: pages, cue: cue, step: { later in session.turn(later ? 1 : -1) }) { open in
            GeometryReader { proxy in
                Canvas { context, size in draw(in: &context, size: size, open: open) }
                    .contentShape(Rectangle())
                    .gesture(open ? DragGesture(minimumDistance: 0).onChanged { drag in go(to: drag.location.x, width: proxy.size.width) } : nil)
            }
        }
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
                               cursorBar: beats.at(player.tick)?.bar, inView: session.inView.flatMap(bars),
                               piece: session.pieceBars, text: text)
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

    /// «Вернуться к курсору · такт 5» while the cursor is out of sight (kit rules, «Лист на пюпитре»; brief 6.8.4 item
    /// 9): the strip's one action. While it plays, why the page does not follow the cursor is its hint (B-66).
    private var cue: PolkaStripCue? {
        guard let away = score.playheadAway else { return nil }
        let bar = player.barNumber(at: away).map { barsText($0, $0, text) }
        let why = pageViews.settings.turning == .scroll ? "polkaPiece.scrolledAway" : "polkaPiece.turnedAway"
        return PolkaStripCue(title: bar.map { text.format("polkaPiece.backToCursor.bar", $0) } ?? text["polkaPiece.backToCursor"],
                             spoken: bar.map { text.format("polkaPiece.backToCursor.spoken", $0) } ?? text["polkaPiece.backToCursor"],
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
        let phrases = session.ownPhrases
        if open {
            if let view = session.inView {
                let window = Path(roundedRect: band(view, y: y, high: PolkaMeasure.stripCell + PolkaSpace.sm, width: width), cornerRadius: PolkaRadius.xs)
                context.fill(window, with: .color(PolkaColor.viewportFill))
                context.stroke(window, with: .color(PolkaColor.controlBorder), lineWidth: PolkaMeasure.controlBorderWidth)
            }
            for (index, phrase) in phrases.enumerated() { cell(phrase, number: index + 1, chosen: phrase == place, y: y, width: width, in: &context) }
            if let place, !phrases.contains(place) { cell(place, number: nil, chosen: true, y: y, width: width, in: &context) }
        } else {
            for (index, phrase) in phrases.enumerated() {
                let span = band(phrase, y: y, high: PolkaMeasure.stripPhraseLine, width: width)
                stroke(span, PolkaColor.pencil, in: &context)
                context.draw(number(index + 1, PolkaMeasure.stripNumber), at: CGPoint(x: span.midX, y: y - PolkaSpace.xs), anchor: .bottom)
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

    /// A phrase's cell in the open strip (`strip-cell` high, on `paper` in a pencil frame, its number by hand), or the
    /// place's: lit as the place is in the notes, `band` in an `edge` frame.
    private func cell(_ stretch: Range<Double>, number: Int?, chosen: Bool, y: CGFloat, width: CGFloat, in context: inout GraphicsContext) {
        let frame = band(stretch, y: y, high: PolkaMeasure.stripCell, width: width).insetBy(dx: PolkaSpace.xxs / 2, dy: 0)
        let shape = Path(roundedRect: frame, cornerRadius: PolkaRadius.xs)
        if number != nil { context.fill(shape, with: .color(PolkaColor.paper)) }
        if chosen { context.fill(shape, with: .color(PolkaColor.band)) }
        context.stroke(shape, with: .color(chosen ? PolkaColor.edge : PolkaColor.pencil),
                       lineWidth: chosen ? PolkaMeasure.stripCellChosen : PolkaMeasure.controlBorderWidth)
        if let number { context.draw(self.number(number, PolkaMeasure.stripCellNumber), at: CGPoint(x: frame.midX, y: frame.midY)) }
    }

    /// A phrase's number in the musician's hand, at the size the strip draws it whatever the system's text size.
    private func number(_ number: Int, _ size: CGFloat) -> Text {
        Text(String(number)).font(PolkaType.handMark.sized(size).fixedFont).foregroundStyle(PolkaColor.pencil)
    }

    /// A touch on the open track: the notes go to that place in the piece, to the start of the own phrase it is in; the
    /// cursor and the place stay (kit «Правило состояния»: «Прокрутка и полоса пьесы курсор и место не трогают»).
    private func go(to location: CGFloat, width: CGFloat) {
        guard width > 0 else { return }
        let tick = Double(min(max(location / width, 0), 1)) * end
        session.jump(to: session.ownPhrases.first { $0.contains(tick) }?.lowerBound ?? tick)
    }
}
