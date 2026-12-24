import SwiftUI

/// «Вся пьеса» (canvas B-07, B-16, P-06; brief 4.7.13): all the piece's lines small over the notes' place, with the
/// musician's own phrases by their names, the chosen place, where they worked and where the sound is; what the marks
/// mean stands under them. A touch of a bar makes it the place and shows it in the notes; the margin puts the panels away
/// and brings them back as it does round the notes (kit rules, «Скрыть панели»), and what the marks mean goes with them;
/// for VoiceOver and Switch Control the sheet, «Вся пьеса», has an action for it.
/// The notes' own view stays under it as it was, and the strip and the shelf stay.
/// It only shows: the phrases, the place, the trace and the hidden notes are their owners'.
struct PolkaWholePiece: View {
    let session: PolkaPieceSession
    @ObservedObject var score: ScoreController
    @ObservedObject var key: KeyViewModel
    @ObservedObject var selection: SelectionModel
    @ObservedObject var trace: PolkaWorkTrace
    @ObservedObject var closed: ClosedNotes
    @ObservedObject var picture: PolkaWholePicture
    /// The panels round the notes are put away.
    let away: Bool
    /// The notes come back, and the sound stops (`PolkaPlacesBeside.leaveWhole`).
    let toNotes: () -> Void
    /// How high what the marks mean is, so every line of the notes shows over it.
    @State private var legendHeight: CGFloat = 0

    init(session: PolkaPieceSession, picture: PolkaWholePicture, away: Bool, toNotes: @escaping () -> Void) {
        self.session = session
        score = session.score
        key = session.score.keyModel
        selection = session.score.selectionModel
        trace = session.tools.trace
        closed = session.tools.hiding.closed
        self.picture = picture
        self.away = away
        self.toNotes = toNotes
    }

    private var text: UIText { session.text }

    /// The top bar over the whole piece: «К нотам», the plate and the piece's title.
    static func header(piece: String, text: UIText, back: @escaping () -> Void) -> some View {
        PolkaPieceTopBar(title: piece, plate: text["polkaPiece.whole"],
                         back: PolkaAction(title: text["polkaPiece.compare.back"], perform: back)) { EmptyView() }
    }

    var body: some View {
        let marks = self.marks
        GeometryReader { proxy in
            let margin = proxy.size.width > proxy.size.height ? PolkaSpace.xxxl + PolkaSpace.xs : PolkaSpace.xxl
            let room = CGSize(width: max(proxy.size.width - margin * 2, 0), height: max(proxy.size.height - legendHeight - PolkaSpace.lg, 0))
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        sheet(marks, margin: margin, scroll: scroll).frame(width: room.width, alignment: .topLeading)
                        PolkaWholeLegend(marks: marks, text: text)
                            .padding(.vertical, PolkaSpace.md)
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { legendHeight = $0 }
                            .polkaAway(away)
                    }
                    .padding(.horizontal, margin)
                    .padding(.top, PolkaSpace.lg)
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: .top)
                    .contentShape(Rectangle())
                    .onTapGesture { session.tools.paperTouched() }
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            // Before what the marks mean is measured there is no room to fit the notes to.
            .task(id: legendHeight > 0 ? wanted(room) : nil) {
                if let wanted = wanted(room), legendHeight > 0 { await picture.make(wanted, page: score.scorePage) }
            }
        }
        .background { paper }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-whole-piece")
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

    /// Where across a picture `width` wide with `margin` at its sides a bar takes a touch: the paper's least margin (kit
    /// token `paper-margin`) goes on into the picture where the margin drawn is narrower.
    nonisolated static func touched(_ width: CGFloat, margin: CGFloat) -> ClosedRange<Double> {
        let paper = Double(max(PolkaSize.paperMargin - margin, 0))
        return paper...max(Double(width) - paper, paper)
    }

    /// The picture with everything over it, or why there is none.
    @ViewBuilder private func sheet(_ marks: PolkaWholeMarks, margin: CGFloat, scroll: ScrollViewProxy) -> some View {
        if let drawn = picture.shown(hiding: closed.hidden) {
            ZStack(alignment: .topLeading) {
                VStack(spacing: 0) {
                    ForEach(Array(drawn.bars.lines(of: drawn.size.height).enumerated()), id: \.offset) { line in
                        Color.clear.frame(height: line.element).id(line.offset)
                    }
                }
                Image(uiImage: drawn.image).resizable().accessibilityHidden(true)
                PolkaWholeMarksView(marks: marks, bars: drawn.bars)
                PolkaWholeCursor(player: session.player, bars: drawn.bars) { scroll.scrollTo($0, anchor: .center) }
            }
            .frame(width: drawn.size.width, height: drawn.size.height)
            .contentShape(Rectangle())
            .gesture(SpatialTapGesture().onEnded { tap in
                let across = Self.touched(drawn.size.width, margin: margin)
                if let bar = drawn.bars.bar(under: tap.location, reach: PolkaSpace.sm, across: across) { show(bar) } else { session.tools.paperTouched() }
            })
            .overlay(alignment: .topLeading) {
                if PolkaPieceNotes.speaks { PolkaWholeSpokenBars(marks: marks, bars: drawn.bars, session: session, choose: show) }
            }
        } else if picture.failed {
            Text(text["polkaPiece.whole.failed"]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted)
                .frame(maxWidth: .infinity)
        }
    }

    /// What the picture is made for now; nil before the notes are drawn.
    private func wanted(_ room: CGSize) -> PolkaWholePicture.Key? {
        guard let piece = score.piece, score.shown else { return nil }
        return PolkaWholePicture.Key(piece: piece.id, notes: score.renders.engravings, semitones: key.shown, room: room, hidden: closed.hidden)
    }

    private var marks: PolkaWholeMarks {
        PolkaWholeMarks(phrases: selection.phrases?.units ?? [], place: selection.selection.map { $0.onset..<$0.end },
                        worked: trace.places.map(\.span), hidden: closed.opened ? nil : closed.span)
    }

    /// A bar touched: it becomes the place, and the notes come back at it, without the sound. Changes the place and
    /// scrolls the notes.
    private func show(_ bar: PolkaWholeBars.Bar) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        toNotes()
        let score = self.score
        Task {
            await score.select(bar.tick, bar.end, replaces: true)
            await score.reveal(bar.tick)
        }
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
                .task { follow(bar.line) }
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
                        .accessibilityHint(text["polkaPiece.whole.bar.hint"])
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction { choose(bar) }
                }
            }
        }
    }
}
