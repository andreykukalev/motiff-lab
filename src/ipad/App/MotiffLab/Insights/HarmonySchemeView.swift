import SwiftUI

/// The harmony scheme drawn (v1.19 plan item 4): the zones' names over their columns, the arrows (`Canvas`), the nodes in
/// their zone's colours with the chord's symbol and name, a descent's beads and its line, «5 раз» on the strongest steps;
/// the chosen move or chord and the path lit while the stretch plays in cobalt. Where everything stands is
/// `HarmonySchemeLayout`'s; a touch is handed on as the layout's `Hit`. VoiceOver reads each node as a button, each step in
/// words («Ля минор → ми мажор, 5 раз») inside «Ходы гармонии», each bead by its symbol.
struct HarmonySchemeView: View {
    /// The stretch whose scheme is drawn (`HarmonyMap.drawn`).
    let stretch: HarmonyMap.Stretch
    let choice: SchemeChoice?
    let lit: HarmonyScheme.Lit?
    let text: UIText
    let tapped: (HarmonySchemeLayout.Hit) -> Void

    private let metrics = HarmonySchemeLayout.Metrics.kit
    /// The layout, worked out once per stretch and room: while the stretch plays only `lit` changes.
    @State private var layouts = HarmonySchemeLayout.Cache()

    var body: some View {
        GeometryReader { proxy in
            let drawn = layouts.layout(stretch, in: proxy.size, metrics: metrics)
            ZStack(alignment: .topLeading) {
                ForEach(drawn.zones, id: \.zone) { zone in
                    Text(text["scheme.zone.\(zone.zone)"]).overline().lineLimit(1).minimumScaleFactor(0.6)
                        .frame(width: zone.width)
                        .position(x: zone.midX, y: metrics.header / 2)
                        .accessibilityHidden(true)
                }
                Canvas { context, _ in paint(drawn, in: &context) }
                    .accessibilityHidden(true)
                ForEach(drawn.nodes, id: \.id) { node in nodeView(node) }
                ForEach(drawn.beads.filter(\.named), id: \.entry) { bead in
                    Text(stretch.beads[bead.entry].symbol ?? "").dsType(.caption).foregroundStyle(Color.ds("ink-2")).fixedSize()
                        .position(x: bead.center.x, y: bead.center.y - bead.radius - metrics.gap)
                        .accessibilityHidden(true)
                }
                ForEach(drawn.arrows.filter { $0.label != nil }, id: \.step) { arrow in
                    Text(text.count("scheme.times", stretch.steps[arrow.step].count)).dsType(.caption)
                        .foregroundStyle(Color.ds(strong(arrow) ? "accent" : "ink-2")).fixedSize()
                        .position(arrow.label ?? arrow.point(0.5))
                        .accessibilityHidden(true)
                }
                steps(drawn)
                beads(drawn)
            }
            .contentShape(Rectangle())
            .onTapGesture { location in
                if let hit = HarmonySchemeLayout.hit(location, in: drawn, metrics: metrics) { tapped(hit) }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["scheme.title"])
    }

    // MARK: - Drawing

    /// The chords of the chosen move, or the chord chosen.
    private var chosenChords: Set<String> {
        if case .move(let id) = choice {
            return Set(stretch.move(id)?.chords ?? [])
        } else if case .chord(let id) = choice {
            return [id]
        } else {
            return []
        }
    }

    /// An arrow in cobalt: a step of the chosen move, or the step lit while the stretch plays.
    private func strong(_ arrow: HarmonySchemeLayout.Arrow) -> Bool {
        if lit?.step == arrow.step { return true }
        if case .move(let id) = choice { return stretch.steps[arrow.step].move == id }
        return false
    }

    private func paint(_ drawn: HarmonySchemeLayout.Drawn, in context: inout GraphicsContext) {
        for zone in drawn.zones.dropFirst() { // the hairlines between the columns
            var line = Path()
            line.move(to: CGPoint(x: zone.minX, y: metrics.header))
            line.addLine(to: CGPoint(x: zone.minX, y: drawn.size.height - metrics.margin))
            context.stroke(line, with: .color(Color.ds("hairline")), lineWidth: 1)
        }
        if drawn.line.count > 1 { // a descent's path, home through each bead to tension
            var path = Path()
            path.addLines(drawn.line)
            context.stroke(path, with: .color(Color.ds("hairline-strong")), lineWidth: 1)
        }
        for arrow in drawn.arrows {
            let colour = Color.ds(strong(arrow) ? "accent" : "ink-2").opacity(arrow.pale && !strong(arrow) ? 0.55 : 1)
            var curve = Path()
            curve.move(to: arrow.start)
            curve.addQuadCurve(to: arrow.end, control: arrow.control)
            context.stroke(curve, with: .color(colour), style: StrokeStyle(lineWidth: arrow.width, lineCap: .round))
            context.fill(head(arrow), with: .color(colour))
        }
        for bead in drawn.beads {
            let entry = stretch.beads[bead.entry]
            let disc = Path(ellipseIn: CGRect(x: bead.center.x - bead.radius, y: bead.center.y - bead.radius, width: 2 * bead.radius, height: 2 * bead.radius))
            if entry.unsure {
                context.stroke(disc, with: .color(Color.ds("ink-3")), style: StrokeStyle(lineWidth: 1, dash: SchemeStroke.dotted))
            } else {
                context.fill(disc, with: .color(Color.ds(HarmonyScheme.zoneColour(stretch.chord(entry.chord)?.zone ?? "aside"))))
            }
            if lit?.bead == bead.entry || choice == .bead(bead.entry) {
                let ring = bead.radius + CGFloat.ds("s-1")
                context.stroke(Path(ellipseIn: CGRect(x: bead.center.x - ring, y: bead.center.y - ring, width: 2 * ring, height: 2 * ring)),
                               with: .color(Color.ds("accent")), lineWidth: 2)
            }
        }
    }

    /// The arrow's head at its end, along the curve's last direction, its size by the arrow's width.
    private func head(_ arrow: HarmonySchemeLayout.Arrow) -> Path {
        let dx = arrow.end.x - arrow.control.x, dy = arrow.end.y - arrow.control.y
        let length = max(1, hypot(dx, dy))
        let along = CGPoint(x: dx / length, y: dy / length), across = CGPoint(x: -along.y, y: along.x)
        let size = metrics.gap + 1.5 * arrow.width
        let base = CGPoint(x: arrow.end.x - along.x * size, y: arrow.end.y - along.y * size)
        var path = Path()
        path.move(to: arrow.end)
        path.addLine(to: CGPoint(x: base.x + across.x * size / 2, y: base.y + across.y * size / 2))
        path.addLine(to: CGPoint(x: base.x - across.x * size / 2, y: base.y - across.y * size / 2))
        path.closeSubpath()
        return path
    }

    /// A node: its zone's tint ringed in its colour, cobalt around it when chosen or lit, the symbol and, where it has the
    /// room, the name; «тянет к G» under a secondary dominant. A button for VoiceOver.
    private func nodeView(_ node: HarmonySchemeLayout.Node) -> some View {
        let chord = stretch.chord(node.id)
        let colour = HarmonyScheme.zoneColour(chord?.zone ?? "aside")
        let on = chosenChords.contains(node.id) || lit?.chord == node.id
        let roomy = node.radius >= 0.9 * metrics.touch
        return ZStack {
            Circle().fill(Color.ds(colour + "-tint"))
            Circle().strokeBorder(Color.ds(colour), lineWidth: SchemeStroke.line)
            if on {
                Circle().strokeBorder(Color.ds("accent"), lineWidth: 2).padding(-CGFloat.ds("s-1"))
            }
            VStack(spacing: 0) {
                Text(chord?.symbol ?? "").dsType(roomy ? .title : .heading)
                if roomy, let name = chord?.name, !name.isEmpty {
                    Text(name).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(width: max(1, 1.6 * node.radius))
        }
        .frame(width: 2 * node.radius, height: 2 * node.radius)
        .overlay(alignment: .bottom) {
            if let pull = chord?.pull {
                Text(text.format("scheme.pull", pull)).dsType(.caption).foregroundStyle(Color.ds("ink-2")).fixedSize()
                    .offset(y: CGFloat.ds("s-5"))
            }
        }
        // VoiceOver's frame is the node's own: its modifiers before `position`, which takes the whole scheme.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(chord.map { chordSaid($0) } ?? "")
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { tapped(.node(node.id)) }
        .position(node.center)
    }

    /// «Am, ля минор, тянет к G, 6 тактов».
    private func chordSaid(_ chord: HarmonyMap.Chord) -> String {
        [chord.symbol, chord.name, chord.pull.map { text.format("scheme.pull", $0) } ?? "", text.count("dna.bars", chord.bars)]
            .filter { !$0.isEmpty }.joined(separator: ", ")
    }

    // MARK: - VoiceOver

    /// Each step in words at its curve's middle, inside «Ходы гармонии»; a step of a move is a button that opens it.
    private func steps(_ drawn: HarmonySchemeLayout.Drawn) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(drawn.arrows, id: \.step) { arrow in
                let step = stretch.steps[arrow.step]
                Color.clear
                    .frame(width: metrics.touch, height: metrics.touch)
                    .accessibilityElement()
                    .accessibilityLabel(HarmonyScheme.said(step, stretch, text))
                    .accessibilityValue(stretch.move(step.move)?.name ?? "")
                    .accessibilityAddTraits(step.move == nil ? .isStaticText : .isButton)
                    .accessibilityAction { if step.move != nil { tapped(.step(arrow.step)) } }
                    .position(arrow.point(0.5))
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["map.progressions"])
    }

    /// Each bead of a descent by its symbol, or as read unsure, a button.
    private func beads(_ drawn: HarmonySchemeLayout.Drawn) -> some View {
        ForEach(drawn.beads, id: \.entry) { bead in
            let entry = stretch.beads[bead.entry]
            Color.clear
                .frame(width: metrics.touch, height: metrics.touch)
                .accessibilityElement()
                .accessibilityLabel(entry.unsure ? text["scheme.unsureChord"] : entry.symbol ?? text["scheme.unsureChord"])
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { tapped(.bead(bead.entry)) }
                .position(bead.center)
        }
    }
}

/// «По порядку» (v1.19 plan item 4): a cell per bar of the stretch in its chord's zone colour, empty for a bar with no chord,
/// dashed where it is read unsure, a small mark after a close; the cells the choice points at ringed in cobalt, the one
/// sounding filled with it. A touch takes the nearer cell (E-scheme-6).
struct HarmonyOrderRow: View {
    let order: [HarmonyMap.Bar]
    /// The drawn stretch, whose chords the cells name.
    let stretch: HarmonyMap.Stretch
    let chosen: Set<Int>
    let sounding: Int?
    let text: UIText
    let tapped: (Int) -> Void

    var body: some View {
        HStack(alignment: .center, spacing: CGFloat.ds("s-3")) {
            Text(text["scheme.order"]).dsType(.label).foregroundStyle(Color.ds("ink-2")).fixedSize()
            GeometryReader { proxy in
                HStack(spacing: SchemeStroke.seam) {
                    ForEach(order.indices, id: \.self) { index in cell(index) }
                }
                .frame(height: proxy.size.height)
                .contentShape(Rectangle())
                .onTapGesture { location in
                    if let index = HarmonyScheme.cell(at: location.x, width: proxy.size.width, count: order.count) { tapped(index) }
                }
            }
            .frame(height: CGFloat.ds("h-touch"))
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["scheme.order"])
    }

    private func cell(_ index: Int) -> some View {
        let bar = order[index]
        let chord = bar.unsure ? nil : stretch.chord(bar.chord)
        let colour = chord.map { HarmonyScheme.zoneColour($0.zone) }
        let shape = RoundedRectangle(cornerRadius: CGFloat.ds("r-xs"))
        let on = chosen.contains(index)
        var fill = "surface"
        if sounding == index {
            fill = "accent-tint-strong"
        } else if let colour {
            fill = colour + "-tint"
        }
        let edge = on ? "accent" : colour ?? "hairline-strong"
        let dash: [CGFloat] = bar.unsure ? SchemeStroke.dashed : []
        return shape
            .fill(Color.ds(fill))
            .overlay(shape.strokeBorder(Color.ds(edge), style: StrokeStyle(lineWidth: on ? 2 : 1, dash: dash)))
            .overlay(alignment: .trailing) {
                if let close = bar.close { // the music closes here: a short stroke after the cell, a full close the bolder
                    Rectangle().fill(Color.ds("ink-2")).frame(width: close == "full" ? SchemeStroke.seam : SchemeStroke.seam / 2)
                        .padding(.vertical, -CGFloat.ds("s-1"))
                        .offset(x: SchemeStroke.seam)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: CGFloat.ds("h-compact"))
            .accessibilityElement()
            .accessibilityLabel(said(bar, chord))
            .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { tapped(index) }
    }

    /// «Такт 5: ля минор, полная остановка».
    private func said(_ bar: HarmonyMap.Bar, _ chord: HarmonyMap.Chord?) -> String {
        let what = bar.unsure ? text["scheme.unsureChord"] : chord.map { $0.name.isEmpty ? $0.symbol : $0.name } ?? text["scheme.noChord"]
        let close = bar.close.map { text["scheme.close.\($0)"] }
        return ["\(text.format("dna.bar", String(bar.bar))): \(what)", close ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

/// The scheme's lines from the kit's tokens: an outline as an icon's (`stroke-icon`), the seam between the cells of «По
/// порядку» and the form strip's parts (half the smallest space), the dashes of what is read unsure and the dots of a
/// small mark.
enum SchemeStroke {
    static var line: CGFloat { CGFloat.ds("stroke-icon") }
    static var seam: CGFloat { CGFloat.ds("s-1") / 2 }
    static var dashed: [CGFloat] { [CGFloat.ds("s-1"), CGFloat.ds("s-1")] }
    static var dotted: [CGFloat] { [seam, seam] }
}
