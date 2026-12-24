import SwiftUI

/// A PDF's line of pages over the shelf (canvas PS-09, PS-16; many pages PD-07), the pages in view in `ink`. A finger on it
/// or led along it has over it the pages it would open, and opens them as it is lifted: none is drawn on the way. For
/// VoiceOver one element that turns the pages.
struct PolkaPdfStrip: View {
    let session: PolkaPdfSession
    @ObservedObject var pdf: PdfController
    /// The page under the finger; nil while none is on the line.
    @GestureState private var touched: Int?

    var body: some View {
        GeometryReader { proxy in
            let map = PolkaPdfLineMap(count: pdf.pageCount, shown: pdf.inView, width: proxy.size.width)
            Canvas { context, size in
                if pdf.page > 0 { Self.draw(map, in: &context, size: size) }
            }
            .contentShape(PolkaStripReach())
            .gesture(leading(map))
            .overlay(alignment: .topLeading) {
                if let touched {
                    let pages = PolkaPdfSession.landing(on: touched, shown: pdf.inView, count: pdf.pageCount)
                    bubble(PolkaPdfSession.numbers(first: pages.lowerBound, last: pages.upperBound))
                        .offset(x: Self.bubble(at: map.middle(pages), width: proxy.size.width),
                                y: -PolkaMeasure.stripBubbleHeight - PolkaSpace.sm)
                }
            }
        }
        .frame(height: PolkaSize.stripRest)
        .background(PolkaColor.paper)
        .allowsHitTesting(pdf.page > 0)
        .accessibilityElement()
        .accessibilityLabel(session.text["polkaPdf.line"])
        .accessibilityValue(PolkaPdfShelf.spoken(pdf, session.text))
        .accessibilityHint(session.text["polkaPdf.line.hint"])
        .accessibilityAdjustableAction { direction in session.turn(forward: direction == .increment) }
        .accessibilityHidden(pdf.page == 0)
        .accessibilityIdentifier("ml-pages-line")
        .polkaAwayWithPanels()
    }

    private func leading(_ map: PolkaPdfLineMap) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($touched) { drag, touched, _ in touched = map.page(at: drag.location.x) }
            .onEnded { drag in session.go(to: map.page(at: drag.location.x)) }
    }

    /// The pages a finger on the line would open (canvas PD-07).
    private func bubble(_ words: String) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.lg)
        return Text(words).font(PolkaType.labelSm.bolder.sized(PolkaMeasure.stripBubbleNumber).fixedFont).monospacedDigit()
            .foregroundStyle(PolkaColor.ink)
            .frame(width: PolkaMeasure.stripBubbleWidth, height: PolkaMeasure.stripBubbleHeight)
            .background { shape.fill(PolkaColor.paper).polkaShadow(PolkaShadow.cue) }
            .overlay { shape.strokeBorder(PolkaColor.hair, lineWidth: PolkaSize.lineWidth) }
            .allowsHitTesting(false)
    }

    /// Where the bubble starts for its middle to be at `x`, whole on the screen.
    nonisolated static func bubble(at x: CGFloat, width: CGFloat) -> CGFloat {
        let half = PolkaMeasure.stripBubbleWidth / 2
        return max(min(x - half, width - PolkaMeasure.stripBubbleWidth - PolkaSpace.sm), PolkaSpace.sm)
    }

    private static func draw(_ map: PolkaPdfLineMap, in context: inout GraphicsContext, size: CGSize) {
        let y = size.height - PolkaSpace.sm
        if map.ruled {
            rule(map, y: y, in: &context)
        } else {
            for page in 1...map.count where !map.shown.contains(page) { line(map.line(page), y: y, inView: false, in: &context) }
            for page in map.shown { line(map.line(page), y: y, inView: true, in: &context) }
        }
        for mark in map.marks {
            let words = Text(mark.words).font((mark.inView ? PolkaType.labelSm.bolder : PolkaType.pageNumber).fixedFont)
                .foregroundStyle(mark.inView ? PolkaColor.ink : PolkaColor.textMuted)
            context.draw(words, at: CGPoint(x: mark.x, y: y - PolkaSpace.xs), anchor: .bottom)
        }
    }

    /// The line with a tick where each page starts, the round pages' longer, and the pages in view over it.
    private static func rule(_ map: PolkaPdfLineMap, y: CGFloat, in context: inout GraphicsContext) {
        var path = Path()
        path.move(to: CGPoint(x: map.start, y: y))
        path.addLine(to: CGPoint(x: map.line(map.count).upperBound, y: y))
        func tick(_ page: Int, _ high: CGFloat) {
            let x = map.line(page).lowerBound
            path.move(to: CGPoint(x: x, y: y - high / 2))
            path.addLine(to: CGPoint(x: x, y: y + high / 2))
        }
        if map.ticksEach { for page in 1...map.count { tick(page, PolkaMeasure.stripPageTick) } }
        for page in map.round { tick(page, PolkaMeasure.stripPageTickRound) }
        context.stroke(path, with: .color(PolkaColor.controlBorder), lineWidth: PolkaMeasure.controlBorderWidth)
        line(map.line(map.shown.lowerBound).lowerBound...map.line(map.shown.upperBound).upperBound, y: y, inView: true, in: &context)
    }

    private static func line(_ line: ClosedRange<CGFloat>, y: CGFloat, inView: Bool, in context: inout GraphicsContext) {
        let path = Path { path in
            path.move(to: CGPoint(x: line.lowerBound, y: y))
            path.addLine(to: CGPoint(x: line.upperBound, y: y))
        }
        context.stroke(path, with: .color(inView ? PolkaColor.ink : PolkaColor.controlBorder),
                       style: StrokeStyle(lineWidth: inView ? PolkaMeasure.stripPageShown : PolkaMeasure.stripPageLine, lineCap: .round))
    }
}
