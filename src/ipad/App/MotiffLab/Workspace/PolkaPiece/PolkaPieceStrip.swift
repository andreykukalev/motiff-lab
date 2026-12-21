import SwiftUI

/// The overview strip, the whole piece in one line (kit rules, «Курсор звука, место и что звучит», «Полоса всей пьесы»;
/// canvas C-01…C-08; brief 6.8.4 item 13): `strip` high over the shelf on `surface-2` under a `hair` line. At its left,
/// `strip-readout` wide, what the place is and what sounds of it (`PolkaStripWords`); in its middle the track: the
/// piece's time across it on `hair` framed in `control-border`, the place in `brass` framed in `edge`, the bar before it
/// hatched while «Такт до места» sounds it, the stretch in view as a window (`viewport-fill` framed in `ink`) and the one
/// red cursor with its dark outline, the first and the last bar under it; at its right, `strip-slot` wide, the cursor's
/// bar of the piece's. A touch or a drag on the track scrolls the notes there, never the cursor or the place
/// (E-strip-3); VoiceOver has the track as one adjustable element, «Обзор пьесы», a screen a step. Narrower than the
/// three, the words at the left go (E-strip-4). Own phrases on the track and «Выбрать фразу N» in the right slot come
/// with the musician's phrases (stage 5; Andrei's answer 1 of 17.12).
struct PolkaPieceStrip: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var player: Player
    @ObservedObject var selection: SelectionModel
    @ObservedObject var score: ScoreController

    init(session: PolkaPieceSession) {
        self.session = session
        player = session.player
        selection = session.score.selectionModel
        score = session.score
    }

    private var text: UIText { session.text }

    var body: some View {
        let shown = words
        ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaSpace.md) {
                readout(shown)
                track(shown).frame(minWidth: PolkaSize.stripSlot)
                slot(shown)
            }
            HStack(spacing: PolkaSpace.md) {
                track(shown)
                slot(shown)
            }
        }
        .padding(.horizontal, PolkaSpace.lg)
        .frame(maxWidth: .infinity)
        .frame(height: PolkaMeasure.stripBeforePupitr)
        .background(PolkaColor.surface2)
        .overlay(alignment: .top) { PolkaRule(colour: PolkaColor.hair) }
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

    // MARK: - The words at the left

    /// The place and what sounds, each line with its swatch: the place's `brass`, the bar before it hatched.
    private func readout(_ words: PolkaStripWords) -> some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            line(words.place, swatch: selection.selection == nil ? nil : Swatch.place)
            line(words.sound, swatch: words.leads ? Swatch.lead : nil)
        }
        .lineLimit(1)
        .frame(width: PolkaSize.stripReadout, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private enum Swatch {
        case place, lead
    }

    private func line(_ line: PolkaStripWords.Line, swatch: Swatch?) -> some View {
        HStack(spacing: PolkaSpace.sm) {
            self.swatch(swatch)
                .frame(width: PolkaSize.placeSwatch.width, height: PolkaSize.placeSwatch.height / 2)
            Text(line.name).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
            if let bars = line.bars {
                Text(bars).polkaText(PolkaType.shelfLabel).foregroundStyle(PolkaColor.ink).monospacedDigit()
            }
        }
    }

    @ViewBuilder private func swatch(_ swatch: Swatch?) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaSpace.xxs)
        switch swatch {
        case .place?:
            shape.fill(PolkaColor.brass).overlay { shape.strokeBorder(PolkaColor.edge, lineWidth: PolkaSize.lineWidth) }
        case .lead?:
            PolkaLeadBarStripes().fill(PolkaColor.brass).clipShape(shape)
                .overlay { shape.strokeBorder(PolkaColor.edge, lineWidth: PolkaSize.lineWidth) }
        case nil:
            Color.clear
        }
    }

    // MARK: - The track

    private func track(_ words: PolkaStripWords) -> some View {
        GeometryReader { proxy in
            Canvas { context, size in draw(in: &context, size: size) }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { drag in go(to: drag.location.x, width: proxy.size.width) })
        }
        .overlay(alignment: .bottom) {
            if let ends = words.ends {
                // On the strip's own `surface-2`, so the window's frame passes behind a bar's number, never through it
                // (S11 of the 1.22 screen check: the frame over «105»).
                HStack {
                    Text(ends.first).background(PolkaColor.surface2)
                    Spacer(minLength: 0)
                    Text(ends.last).background(PolkaColor.surface2)
                }
                .polkaText(PolkaType.small).foregroundStyle(PolkaColor.textMuted).monospacedDigit()
                .allowsHitTesting(false)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement()
        .accessibilityLabel(text["polkaPiece.strip"])
        .accessibilityIdentifier("ml-strip")
        .accessibilityValue(words.inView ?? text.format("polkaPiece.strip.value", String(score.pages.first), String(score.pages.count)))
        .accessibilityAdjustableAction { direction in session.turn(direction == .increment ? 1 : -1) }
    }

    private var end: Double { max(session.pieceEnd, 1) }

    private func x(_ tick: Double, _ width: CGFloat) -> CGFloat {
        CGFloat(min(max(tick / end, 0), 1)) * width
    }

    /// The stretch from `start` to `end` across the track `row`, never narrower than its frame.
    private func band(_ start: Double, _ end: Double, in row: CGRect) -> CGRect {
        let left = x(start, row.width)
        return CGRect(x: left, y: row.minY, width: max(x(end, row.width) - left, PolkaMeasure.stripPlaceBorder * 2), height: row.height)
    }

    private func draw(in context: inout GraphicsContext, size: CGSize) {
        let row = CGRect(x: 0, y: (size.height - PolkaMeasure.stripTrack) / 2, width: size.width, height: PolkaMeasure.stripTrack)
        let track = Path(roundedRect: row, cornerRadius: PolkaRadius.xs)
        context.fill(track, with: .color(PolkaColor.hair))
        context.stroke(track, with: .color(PolkaColor.controlBorder), lineWidth: PolkaSize.lineWidth)
        if let place = selection.selection {
            if let sounding = player.selection, sounding.lowerBound < place.onset {
                let lead = band(sounding.lowerBound, place.onset, in: row)
                var hatched = context
                hatched.clip(to: Path(lead))
                hatched.fill(PolkaLeadBarStripes().path(in: lead), with: .color(PolkaColor.brass))
            }
            let shape = Path(roundedRect: band(place.onset, place.end, in: row), cornerRadius: PolkaSpace.xxs)
            context.fill(shape, with: .color(PolkaColor.brass))
            context.stroke(shape, with: .color(PolkaColor.edge), lineWidth: PolkaMeasure.stripPlaceBorder)
        }
        if let view = session.inView {
            let window = Path(roundedRect: band(view.lowerBound, view.upperBound, in: row).insetBy(dx: 0, dy: -PolkaSpace.sm),
                              cornerRadius: PolkaMeasure.stripViewportRadius)
            context.fill(window, with: .color(PolkaColor.viewportFill))
            context.stroke(window, with: .color(PolkaColor.ink), lineWidth: PolkaMeasure.stripViewportBorder)
        }
        // The cursor whole at the piece's ends too, where half of it would fall off the track; its outline under it.
        let outline = PolkaMeasure.soundLine + PolkaSize.lineWidth * 2
        let at = min(max(x(player.tick, size.width), outline / 2), size.width - outline / 2)
        var cursor = Path()
        cursor.move(to: CGPoint(x: at, y: PolkaSpace.xs))
        cursor.addLine(to: CGPoint(x: at, y: size.height - PolkaSpace.xs))
        context.stroke(cursor, with: .color(PolkaColor.ledge), style: StrokeStyle(lineWidth: outline, lineCap: .round))
        context.stroke(cursor, with: .color(PolkaColor.playhead), style: StrokeStyle(lineWidth: PolkaMeasure.soundLine, lineCap: .round))
    }

    /// A touch on the track: the notes go to that place in the piece; the cursor and the place stay (kit «Правило
    /// состояния»: «Прокрутка и полоса пьесы курсор и место не трогают»).
    private func go(to location: CGFloat, width: CGFloat) {
        guard width > 0 else { return }
        session.show(tick: Double(min(max(location / width, 0), 1)) * end)
    }

    // MARK: - The slot at the right

    /// The cursor's bar in the cursor's colour (`playhead-text` on `surface-2`) over the piece's bars.
    private func slot(_ words: PolkaStripWords) -> some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            if let bar = words.cursorBar {
                HStack(spacing: PolkaSpace.xs) {
                    RoundedRectangle(cornerRadius: PolkaSize.lineWidth).fill(PolkaColor.playhead)
                        .frame(width: PolkaMeasure.soundLine, height: PolkaSpace.md)
                    Text(bar).polkaText(PolkaType.labelSm).foregroundStyle(PolkaColor.playheadText).monospacedDigit()
                }
            }
            if let of = words.ofBars {
                Text(of).polkaText(PolkaType.small).foregroundStyle(PolkaColor.textMuted)
            }
        }
        .lineLimit(1)
        .frame(width: PolkaSize.stripSlot, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// The hatching of the bar before the place while «Такт до места» sounds it (kit rules, «Курсор звука, место и что
/// звучит»: «Заштрихован латунью»): slanted stripes, one filled and one clear, each `lead-bar-stripe` wide, counted from
/// the left; filled with the brass the place is on the strip, as the page's take the place's `band` (score.css `.lead-bar`).
struct PolkaLeadBarStripes: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let stripe = PolkaMeasure.leadBarStripe
        var x = rect.minX - rect.height
        while x < rect.maxX {
            path.move(to: CGPoint(x: x, y: rect.maxY))
            path.addLine(to: CGPoint(x: x + rect.height, y: rect.minY))
            path.addLine(to: CGPoint(x: x + rect.height + stripe, y: rect.minY))
            path.addLine(to: CGPoint(x: x + stripe, y: rect.maxY))
            path.closeSubpath()
            x += stripe * 2
        }
        return path
    }
}
