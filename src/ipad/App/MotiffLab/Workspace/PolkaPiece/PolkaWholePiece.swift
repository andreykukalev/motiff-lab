import SwiftUI

/// «Вся пьеса» (canvas B-07, B-16, P-06; brief 4.7.13): the lines of the notes, small, in columns over the notes' place, with the
/// musician's own phrases by their names, the chosen place, where they worked, the places they named, their colours and where the sound is; what the marks
/// mean stands under them. A touch of a bar makes it the place and shows it in the notes; the margin puts the panels away
/// and brings them back as it does round the notes (kit rules, «Скрыть панели»), and what the marks mean goes with them;
/// for VoiceOver and Switch Control the sheet, «Вся пьеса», has an action for it.
/// The notes' own view stays under it as it was, and the shelf stays; the piece's map does not, as the piece is all here (Andrei, 29.12).
/// While «Сыграть сразу» is open a touched bar takes its line for it, and the whole piece stays (PolkaPlayNow).
/// «Как устроена» colours bars, shows where the key, the meter and the tempo change, and the app's version of the sections over it (PolkaStructure); the musician's own
/// sections are marked here (PolkaSectionMarking), a bar touched then starting one, and their line is at the foot (PolkaWholeFoot).
/// It only shows: the phrases, the place, the trace, the marks and the hidden notes are their owners'.
struct PolkaWholePiece: View {
    let session: PolkaPieceSession
    @ObservedObject var score: ScoreController
    @ObservedObject var selection: SelectionModel
    @ObservedObject var trace: PolkaWorkTrace
    @ObservedObject var closed: ClosedNotes
    @ObservedObject var marksModel: MarksModel
    @ObservedObject var bookmarks: ContentsController
    @ObservedObject var playNow: PolkaPlayNow
    @ObservedObject var own: PolkaOwnReading
    @ObservedObject var marking: PolkaSectionMarking
    @ObservedObject var picture: PolkaWholePicture
    /// The screen's panel, and the one kept behind the notes too: what of «Как устроена» shows over them goes with it.
    @Binding var panel: PolkaPieceScreen.Panel?
    let kept: PolkaPieceScreen.Panel?
    /// The iPad is on its side.
    let landscape: Bool
    /// The panels round the notes are put away.
    let away: Bool
    /// The notes come back, at the bar if one was touched, and the sound stops (`PolkaPlacesBeside.leave`).
    let toNotes: (Range<Double>?) -> Void
    @Environment(\.accessibilityReduceMotion) private var still

    init(session: PolkaPieceSession, picture: PolkaWholePicture, open: Binding<PolkaOpenPanel>, landscape: Bool, away: Bool, toNotes: @escaping (Range<Double>?) -> Void) {
        self.session = session
        score = session.score
        selection = session.score.selectionModel
        trace = session.tools.trace
        closed = session.tools.hiding.closed
        marksModel = session.score.marksModel
        bookmarks = session.phrases.bookmarks.kept
        playNow = session.offers.playNow
        own = session.offers.structure.own
        marking = session.offers.structure.marking
        self.picture = picture
        _panel = open.shown
        kept = open.wrappedValue.kept
        self.landscape = landscape
        self.away = away
        self.toNotes = toNotes
    }

    private var text: UIText { session.text }

    /// A touched bar's place is taken for «Сыграть сразу», which is open.
    private var takes: Bool { playNow.screen == .cards }

    /// What the sheet is for now: the notes' marks, the musician marking their sections, or the app's version of them beside theirs.
    private var sectionsOnly: Bool { marking.on || kept == .sectionGuess }

    var body: some View {
        let marks = sectionsOnly ? self.marks.sectionsAlone : self.marks
        VStack(spacing: 0) {
            sheet(marks).overlay(alignment: .bottom) {
                // It has no strip: what the screen has to say stands over its foot, as over the lanes'.
                if !away { PolkaPieceLine(session: session, under: .whole, labelling: false).padding(.bottom, PolkaSpace.sm).polkaCatches() }
            }
            // With the panels away the sheet has its room too, and the shelf's (`PolkaPieceFrame.grows`).
            if !away { PolkaWholeFoot(session: session, panel: $panel).transition(.opacity.animation(still ? nil : PolkaMotion.panelMove)) }
        }
        .background { paper }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-whole-piece")
        // What was worked at since the piece opened (a take, a try) is read as the whole piece opens.
        .task { await trace.read() }
    }

    private func sheet(_ marks: PolkaWholeMarks) -> some View {
        GeometryReader { proxy in
            let margin = proxy.size.width > proxy.size.height ? PolkaSpace.xxxl + PolkaSpace.xs : PolkaSpace.xxl
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        notes(marks, room: proxy.size.width, margin: margin, scroll: scroll).frame(maxWidth: .infinity)
                        if !sectionsOnly {
                            PolkaWholeLegend(marks: marks, hint: takes ? "polkaPiece.whole.hint.takes" : "polkaPiece.whole.hint", text: text)
                                .padding(.vertical, PolkaSpace.md)
                                .polkaAway(away)
                        }
                    }
                    .padding(.horizontal, margin)
                    .padding(.top, PolkaSpace.lg)
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: .top)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: paperTouched)
                    .polkaListTouch { _ in paperTouched() }
                }
                .scrollBounceBehavior(.basedOnSize)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { picture.room = $0 }
            }
            .task(id: wanted) {
                if let wanted { await picture.make(wanted, page: score.scorePage) }
            }
        }
    }

    /// The margin touched: the panels go or come back, but not from under the marking.
    private func paperTouched() {
        if !marking.on { session.tools.paperTouched() }
    }

    /// The paper under it all: the sheet for VoiceOver and Switch Control, whose action does what a touch of the margin does.
    private var paper: some View {
        PolkaColor.page
            .accessibilityElement()
            .accessibilityLabel(text["polkaPiece.whole"])
            .accessibilityActions {
                Button(text[Self.panels(away: away).name]) { if away { session.tools.panels.bringBack() } else { session.tools.panels.hide() } }
            }
    }

    /// What the sheet's action does with the panels.
    nonisolated static func panels(away: Bool) -> PolkaSheetElement.Action { away ? .showPanels : .hidePanels }

    /// Where across a picture `width` wide a bar takes a touch, `fit` its size on the screen and `margin` the paper at its sides
    /// there: the paper's least margin (kit token `paper-margin`) goes on into the picture where that is narrower.
    nonisolated static func touched(_ width: CGFloat, margin: CGFloat, fit: CGFloat = 1) -> ClosedRange<Double> {
        let paper = Double(max(PolkaSize.paperMargin - margin, 0) / fit)
        return paper...max(Double(width) - paper, paper)
    }

    /// How large a picture `width` wide is shown in a `room` across: as it was made, else as a whole smaller, with the lines and
    /// the columns it has.
    nonisolated static func fit(_ width: CGFloat, room: CGFloat) -> CGFloat {
        width > 0 ? min(1, max(room, 1) / width) : 1
    }

    /// The picture with everything over it, or why there is none.
    @ViewBuilder private func notes(_ marks: PolkaWholeMarks, room: CGFloat, margin: CGFloat, scroll: ScrollViewProxy) -> some View {
        if let drawn = picture.shown(hiding: closed.hidden) {
            let fit = Self.fit(drawn.size.width, room: room - margin * 2)
            let across = Self.touched(drawn.size.width, margin: (room - drawn.size.width * fit) / 2, fit: fit)
            let pen = PolkaWholePen(bars: drawn.bars, numbers: drawn.numbers)
            let touched = { (place: CGPoint) in
                if let bar = drawn.bars.bar(under: place, reach: PolkaSpace.sm, across: across) { return show(bar) }
                // The line of a section over its bars.
                if marking.on, let bar = drawn.bars.bar(under: CGPoint(x: place.x, y: place.y + PolkaSpace.lg), reach: 0, across: across) { return marking.choose(at: bar.tick) }
                paperTouched()
            }
            ZStack(alignment: .topLeading) {
                ForEach(Array(drawn.bars.lines.enumerated()), id: \.offset) { line in
                    Color.clear.frame(width: line.element.width, height: line.element.height).id(line.offset).padding(.top, line.element.minY)
                }
                Image(uiImage: drawn.image).resizable().accessibilityHidden(true)
                PolkaWholeMarksView(marks: marks, pen: pen)
                PolkaWholeStructure(structure: session.offers.structure, pen: pen, panel: kept)
                PolkaWholeCursor(player: session.player, bars: drawn.bars) { scroll.scrollTo($0, anchor: .center) }
            }
            .onReceive(session.offers.structure.looked) { tick in
                if let bar = drawn.bars.bar(at: tick) { withAnimation(still ? nil : PolkaMotion.panelMove) { scroll.scrollTo(bar.line, anchor: .center) } }
            }
            .frame(width: drawn.size.width, height: drawn.size.height)
            .contentShape(Rectangle())
            .gesture(SpatialTapGesture().onEnded { tap in touched(tap.location) })
            .overlay(alignment: .topLeading) {
                if PolkaPieceNotes.speaks { PolkaWholeSpokenBars(marks: marks, bars: drawn.bars, session: session, hint: barHint, choose: show) }
            }
            .overlay(alignment: .topLeading) {
                if marking.on, let section = marking.section, let stands = marking.stands {
                    PolkaWholeSectionGrips(section: section, ticks: stands, marking: marking, pen: pen, fit: fit, text: text)
                }
            }
            .scaleEffect(fit, anchor: .topLeading)
            .frame(width: drawn.size.width * fit, height: drawn.size.height * fit, alignment: .topLeading)
            .overlay(alignment: .topLeading) { lens(drawn, fit: fit) }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { picture.sheet = $0 }
            .polkaListTouch { place in touched(CGPoint(x: place.x / fit, y: place.y / fit)) }
        } else if picture.failed {
            Text(text["polkaPiece.whole.failed"]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted)
                .frame(maxWidth: .infinity)
        }
    }

    /// The magnifier while a finger leads an edge of a section.
    @ViewBuilder private func lens(_ drawn: PolkaWholePicture.Drawn, fit: CGFloat) -> some View {
        if let edge = marking.edge, edge.led, let bar = drawn.bars.bar(at: edge.to), let sheet = picture.sheet {
            let at = CGPoint(x: bar.x(of: edge.to) * fit, y: bar.frame.midY * fit), sides = marking.sides(of: edge.from)
            let size = CGSize(width: drawn.size.width * fit, height: drawn.size.height * fit)
            let corner = PolkaWholeLens.corner(over: at, lines: bar.above * fit...bar.below * fit, sheet: size,
                                               seen: picture.room.minY - sheet.minY...max(picture.room.maxY, picture.room.minY) - sheet.minY)
            PolkaWholeLens(image: drawn.image, size: size, at: at, sides: (sides.before?.text, sides.after?.text))
                .offset(x: corner.x, y: corner.y)
        }
    }

    /// What the picture is made for now; nil before the notes are drawn.
    private var wanted: PolkaWholePicture.Key? {
        guard let piece = score.piece, score.shown, score.pages.layout > 0, let screen = score.webView.window?.windowScene?.screen else { return nil }
        return PolkaWholePicture.Key(piece: piece.id, layout: score.pages.layout, sheet: .init(landscape: landscape, screen: screen.bounds.size), hidden: closed.hidden)
    }

    private var marks: PolkaWholeMarks {
        // Sections stand where phrases do, and are what the piece is made of.
        PolkaWholeMarks(sections: own.sections, phrases: own.sections.isEmpty ? selection.phrases?.units ?? [] : [], place: selection.chosen.map { $0.onset..<$0.end }, taken: selection.taken,
                        worked: trace.places.map(\.span), named: session.phrases.bookmarks.placeNames,
                        // Hidden with the stylus' ink, as on the page (score.css).
                        coloured: marksModel.hiddenLayers.contains("ink") ? [] : marksModel.marks.highlights, hidden: closed.opened ? nil : closed.span)
    }

    /// The words' key of what a bar's action does.
    private var barHint: String {
        marking.on ? "polkaPiece.sections.bar" : takes ? "polkaPiece.whole.bar.takes" : "polkaPiece.whole.bar.hint"
    }

    /// A bar touched: a section starts there while the sections are marked; «Сыграть сразу», while it is open, takes its line; else it becomes the place, and the notes come back at it, without the sound.
    private func show(_ bar: PolkaWholeBars.Bar) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        if marking.on { return marking.touched(bar.tick..<bar.end) }
        if takes { return playNow.touched(bar.tick) }
        toNotes(bar.tick..<bar.end)
    }
}

/// The sound's position over the whole piece: the notes' red line across the line it is on. It alone follows the player;
/// `follow` is told the line it is on as the picture comes and, while the sound plays, each time it goes to another.
private struct PolkaWholeCursor: View {
    @ObservedObject var player: Player
    let bars: PolkaWholeBars
    let follow: (_ line: Int) -> Void

    var body: some View {
        let bar = bars.bar(at: player.tick)
        if let bar {
            Capsule().fill(PolkaColor.playhead)
                .frame(width: PolkaMeasure.soundLine, height: bar.frame.height + PolkaSpace.sm)
                .offset(x: bar.x(of: player.tick) - PolkaMeasure.soundLine / 2, y: bar.frame.minY - PolkaSpace.xs)
                .accessibilityHidden(true)
                .task(id: bars) { follow(bar.line) }
                .onChange(of: bar.line) { _, line in if player.state == .playing { follow(line) } }
        }
    }
}

/// The bars of the whole piece for VoiceOver, each over its bar: «такт 5», with the phrase that starts in it, whether it
/// is in the chosen place and whether the musician worked there. Its touch is the sheet's.
private struct PolkaWholeSpokenBars: View {
    let marks: PolkaWholeMarks
    let bars: PolkaWholeBars
    let session: PolkaPieceSession
    /// The words' key of what a bar's action does.
    let hint: String
    let choose: (PolkaWholeBars.Bar) -> Void

    var body: some View {
        let text = session.text
        ZStack(alignment: .topLeading) {
            ForEach(bars.bars) { bar in
                if let number = session.player.barNumber(at: bar.tick) {
                    Color.clear
                        .frame(width: bar.frame.width, height: bar.frame.height)
                        .offset(x: bar.frame.minX, y: bar.frame.minY)
                        .allowsHitTesting(false)
                        .accessibilityElement()
                        .accessibilityLabel(barsText(number, number, text))
                        .accessibilityValue(marks.words(of: bar.tick..<bar.end, beats: session.player.barBeats, text))
                        .accessibilityHint(text[hint])
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction { choose(bar) }
                }
            }
        }
    }
}
