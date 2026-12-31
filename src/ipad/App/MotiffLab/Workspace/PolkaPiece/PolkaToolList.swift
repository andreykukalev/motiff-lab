import SwiftUI

/// A tool's card as it stands now, and what a touch of its header does.
struct PolkaToolFace {
    let look: PolkaToolLook
    var detail: PolkaToolDetail?
    let press: () -> Void
}

/// The cards of «Инструменты» one under another, in the musician's order (PolkaToolOrder), which a card's grip changes: the card goes
/// with the finger under its shadow, the others make room for it, and a dashed frame stands where it will be (canvas TL-01). As the
/// panel opens, the card asked for or the first that acts is in view (PolkaToolArrival).
struct PolkaToolList<Content: View>: View {
    @ObservedObject var cards: PolkaToolCards
    @ObservedObject var order = PolkaToolOrder.shared
    let text: UIText
    /// Of the panel the list scrolls in, and from the top of what scrolls there to the first card.
    let scroll: ScrollViewProxy
    var lead = PolkaSpace.md
    let face: (PolkaTool) -> PolkaToolFace
    @ViewBuilder let content: (PolkaTool) -> Content
    @State private var heights: [PolkaTool: CGFloat] = [:]
    @State private var room: CGFloat = 0
    @State private var drag: PolkaRowDrag<PolkaTool>?
    /// The list has gone where it opens.
    @State private var arrived = false
    @Environment(\.polkaPanelLeft) private var left
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        VStack(spacing: 0) {
            ForEach(order.tools) { tool in row(tool, face(tool)) }
        }
        // A card unfolds and folds with the cards under it (behavior.md, part 10, «Движение»).
        .animation(still ? nil : PolkaMotion.panelMove, value: cards.expanded)
        // The first card's gap, which each has over it.
        .padding(.top, -PolkaToolMeasure.gap)
        .onGeometryChange(for: CGFloat.self) { $0.bounds(of: .scrollView)?.height ?? 0 } action: { room = $0 }
        .onChange(of: room) { _, _ in arrive() }
        .onChange(of: heights) { _, _ in
            // A card folded or grew under the finger: where the others stand is not known to the drag.
            drag = nil
            arrive()
        }
        .onChange(of: cards.openings) { _, _ in
            arrived = false
            arrive()
        }
        .onChange(of: cards.wanted) { _, wanted in
            if arrived, let wanted { bring(wanted) }
        }
    }

    private func row(_ tool: PolkaTool, _ face: PolkaToolFace) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaToolMeasure.radius), lifted = drag?.row == tool
        return PolkaToolCard(tool: tool, look: face.look, detail: face.detail, text: text, press: face.press) {
            PolkaRowGrip(label: text.format("polkaPiece.tools.move", text[tool.title]), up: text["polkaPiece.tools.move.up"], down: text["polkaPiece.tools.move.down"],
                      onAmber: face.look == .acting, canRise: tool != order.tools.first, canSink: tool != order.tools.last,
                      step: { step(tool, by: $0) }, drag: { dragged(tool, $0, $1) })
                .accessibilityIdentifier("ml-tools-grip-\(tool.rawValue)")
        } content: {
            content(tool)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heights[tool] = $0 }
        .background { if lifted { shape.fill(PolkaColor.paper).polkaShadow(PolkaShadow.cue) } }
        .offset(y: drag?.shift(of: tool) ?? 0)
        .animation(lifted || drag == nil || still ? nil : .easeOut(duration: PolkaMotion.reorder), value: drag?.order)
        .background {
            if lifted, let drag {
                shape.strokeBorder(PolkaColor.edge, style: StrokeStyle(lineWidth: PolkaToolMeasure.actingLine, dash: PolkaSize.guessDash)).offset(y: drag.waiting)
            }
        }
        .padding(.top, PolkaToolMeasure.gap)
        .id(tool)
        .zIndex(lifted ? 1 : 0)
    }

    // MARK: - The order

    private func dragged(_ tool: PolkaTool, _ phase: PolkaGripTouch.Phase, _ finger: CGFloat) {
        switch phase {
        case .began: if drag == nil { drag = PolkaRowDrag(tool, in: order.tools, heights: heights, gap: PolkaToolMeasure.gap, finger: finger) }
        case .moved: if drag?.row == tool { drag?.move(to: finger) }
        case .ended, .cancelled:
            guard let made = drag, made.row == tool else { return }
            if phase == .ended { order.keep(made.order) }
            drag = nil
        }
    }

    /// One place up or down, by VoiceOver or a keyboard, which hears where it came to.
    private func step(_ tool: PolkaTool, by step: Int) {
        guard drag == nil, let moved = PolkaToolOrder.moved(tool, by: step, in: order.tools), let at = moved.firstIndex(of: tool) else { return }
        withAnimation(still ? nil : .easeOut(duration: PolkaMotion.reorder)) { order.keep(moved) }
        UIAccessibility.post(notification: .announcement, argument: text.format("polkaPiece.tools.moved", text[tool.title], String(at + 1), String(moved.count)))
    }

    // MARK: - What is in view

    /// Once as the panel opens, when every card has its height.
    private func arrive() {
        guard !arrived, room > 0, order.tools.allSatisfy({ heights[$0] != nil }) else { return }
        arrived = true
        if let card = cards.wanted ?? PolkaToolArrival.card(order.tools, heights: heights, acting: cards.acting, lead: lead, scroll: left?.scroll ?? 0, room: room) {
            bring(card)
        }
    }

    /// Once the card has unfolded.
    private func bring(_ card: PolkaTool) {
        cards.shown()
        Task { scroll.scrollTo(card, anchor: .top) }
    }
}
