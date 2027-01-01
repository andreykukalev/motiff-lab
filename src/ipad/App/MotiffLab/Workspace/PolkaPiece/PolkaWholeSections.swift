import SwiftUI

/// What «Как устроена» draws over the picture of the whole piece (PolkaStructure): the bars it colours and the changes while its `panel` is open, the
/// musician's sections always, and the app's version of them while that is. Each comes and goes softly (brief, rule 22); nothing engraves the notes again.
struct PolkaWholeStructure: View {
    @ObservedObject var structure: PolkaStructure
    @ObservedObject var own: PolkaOwnReading
    @ObservedObject var marking: PolkaSectionMarking
    let pen: PolkaWholePen
    let panel: PolkaPieceScreen.Panel?
    @Environment(\.accessibilityReduceMotion) private var still

    init(structure: PolkaStructure, pen: PolkaWholePen, panel: PolkaPieceScreen.Panel?) {
        self.structure = structure
        own = structure.own
        marking = structure.marking
        self.pen = pen
        self.panel = panel
    }

    var body: some View {
        let open = panel == .structure
        let guess = panel == .sectionGuess ? structure.guess?.sections ?? [] : []
        ZStack(alignment: .topLeading) {
            if open, let tint = structure.tint, let places = structure.places(of: tint) {
                PolkaWholeTintView(places: places, bars: pen.bars).id(tint).transition(.opacity)
            }
            if !sections.isEmpty || !guess.isEmpty { PolkaWholeSectionsView(own: sections, guess: guess, pen: pen).transition(.opacity) }
            if open, let changes = structure.answer?.printed.changes, !changes.isEmpty {
                PolkaWholeFlags(changes: changes, bars: pen.bars).transition(.opacity)
            }
        }
        .animation(still ? nil : .easeOut(duration: PolkaMotion.popover), value: structure.tint)
        .animation(still ? nil : .easeOut(duration: PolkaMotion.popover), value: panel)
    }

    /// The musician's sections as they stand now.
    private var sections: [PolkaWholeSectionsView.Own] {
        let chosen = marking.on ? marking.section : nil
        return zip(own.sections, PolkaSectionMarking.shown(own.sections, edge: marking.edge))
            .map { PolkaWholeSectionsView.Own(ticks: $1, name: $0.name, chosen: $0 == chosen) }
    }
}

/// The bars «Новое» or «Повторы» colours over the picture of the whole piece (canvas VP-02), each run in the app's colour.
struct PolkaWholeTintView: View {
    let places: [StructureAnswer.Stretch]
    let bars: PolkaWholeBars

    var body: some View {
        Canvas { context, _ in
            for run in places.flatMap({ bars.runs(of: $0.ticks) }) {
                context.fill(Path(roundedRect: run.frame.insetBy(dx: 0, dy: -PolkaSpace.xs), cornerRadius: PolkaRadius.xs),
                             with: .color(PolkaColor.app.opacity(PolkaMeasure.wholeNewTint)))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The musician's sections over the notes, the chosen one on grey under a thicker line, and the app's version dashed: under the notes beside theirs, else
/// where theirs would stand (canvas VP-06…VP-12, O-06).
struct PolkaWholeSectionsView: View {
    /// A section as it stands now, its edge led with the finger too.
    struct Own: Equatable {
        let ticks: Range<Double>
        let name: String?
        var chosen = false
    }

    let own: [Own]
    let guess: [SectionGuessAnswer.Section]
    let pen: PolkaWholePen

    var body: some View {
        Canvas { context, _ in
            for run in own.filter(\.chosen).flatMap({ pen.bars.runs(of: $0.ticks) }) {
                context.fill(Path(roundedRect: run.frame.insetBy(dx: 0, dy: -PolkaSpace.xs), cornerRadius: PolkaRadius.xs),
                             with: .color(PolkaColor.pencil.opacity(PolkaMeasure.wholeSectionChosen)))
            }
            for section in own { pen.section(section.ticks, named: section.chosen ? nil : section.name, chosen: section.chosen, in: &context) }
            for section in guess { pen.guess(section, under: !own.isEmpty, in: &context) }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Where the key, the meter or the tempo changes (canvas VP-03): a flag in the app's colour at the bar's start, its words on it.
struct PolkaWholeFlags: View {
    let changes: [StructureAnswer.Change]
    let bars: PolkaWholeBars

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(changes, id: \.onset) { change in
                if let bar = bars.bar(at: change.onset) {
                    let top = bar.above - PolkaMeasure.wholeChangeFlag
                    Rectangle().fill(PolkaColor.app)
                        .frame(width: PolkaMeasure.wholeChangeLine, height: bar.frame.maxY + PolkaSpace.xs - top)
                        .offset(x: bar.frame.minX - PolkaMeasure.wholeChangeLine / 2, y: top)
                    Text(change.text).font(PolkaType.basisTag.fixedFont).foregroundStyle(PolkaColor.page).fixedSize()
                        .padding(.horizontal, PolkaSpace.sm)
                        .frame(height: PolkaMeasure.wholeChangeFlag)
                        .background(PolkaColor.app, in: UnevenRoundedRectangle(topLeadingRadius: PolkaRadius.xs, bottomLeadingRadius: 0,
                                                                              bottomTrailingRadius: PolkaRadius.sm, topTrailingRadius: PolkaRadius.sm))
                        .offset(x: bar.frame.minX - PolkaMeasure.wholeChangeLine / 2, y: top)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// What of the chosen section is touched while the sections are marked (canvas VP-06…VP-09): its name on its bracket, «назвать» where it has none,
/// and a ring at each of its two edges, dragged or touched, whose touch is 44 on the screen however small the picture is shown (`fit`).
struct PolkaWholeSectionGrips: View {
    let section: OwnReadingAnswer.Section
    /// Where it stands now.
    let ticks: Range<Double>
    let marking: PolkaSectionMarking
    let pen: PolkaWholePen
    let fit: CGFloat
    let text: UIText

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let place = title {
                Button(action: marking.startNaming) {
                    Text(section.name ?? text["polkaPiece.sections.unnamed"]).font(PolkaType.handMark.sized(PolkaMeasure.phraseName).fixedFont)
                        .lineLimit(1)
                        .foregroundStyle(section.name == nil ? PolkaColor.textMuted : PolkaColor.pencil)
                        .padding(.horizontal, PolkaSpace.xs)
                        .background { PolkaColor.page.frame(height: PolkaSpace.lg) }
                        .frame(maxWidth: place.width, minHeight: PolkaSize.touchMin, alignment: .leading)
                        .fixedSize(horizontal: true, vertical: false)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.sm))
                .accessibilityLabel(text.format("polkaPiece.sections.name.spoken", section.name ?? text["polkaPiece.sections.noName"], section.addressSpoken))
                .offset(x: place.minX, y: place.midY - PolkaSize.touchMin / 2)
            }
            ring(at: section.onset, shown: ticks.lowerBound, opens: true)
            ring(at: section.end, shown: ticks.upperBound, opens: false)
        }
    }

    /// Where its name stands on the bracket: on its first line with room for one.
    private var title: CGRect? {
        let frames = pen.bars.runs(of: ticks).map(pen.bracket(over:))
        guard let place = pen.named(frames, width: PolkaSpace.xxxl * 2) else { return nil }
        return CGRect(x: place.room.lowerBound + PolkaSpace.xs, y: frames[place.line].minY,
                      width: max(place.room.upperBound - place.room.lowerBound - PolkaSpace.sm, 0), height: 0)
    }

    @ViewBuilder private func ring(at tick: Double, shown: Double, opens: Bool) -> some View {
        if let at = pen.bars.edge(shown, opens: opens) {
            PolkaWholeRing(at: at, tick: tick, opens: opens, marking: marking, bars: pen.bars, fit: fit, text: text)
        }
    }
}

/// One ring, on the edge at `tick` of the piece.
private struct PolkaWholeRing: View {
    let at: CGPoint
    let tick: Double
    let opens: Bool
    let marking: PolkaSectionMarking
    let bars: PolkaWholeBars
    let fit: CGFloat
    let text: UIText
    /// Where the finger came down in the sheet, and where the ring then stood.
    @State private var held: (finger: CGPoint, ring: CGPoint)?

    var body: some View {
        let touch = PolkaSize.touchMin / fit
        let sides = marking.sides(of: tick)
        let both = sides.before != nil && sides.after != nil
        Circle().strokeBorder(PolkaColor.pencil, lineWidth: PolkaMeasure.selectedBorder)
            .background(PolkaColor.page, in: Circle())
            .frame(width: PolkaMeasure.wholeBoundaryRing, height: PolkaMeasure.wholeBoundaryRing)
            .scaleEffect(1 / fit)
            .frame(width: touch, height: touch)
            .overlay { PolkaGripTouch(act: led) }
            .polkaListTouch(nil)
            .accessibilityElement()
            .accessibilityLabel(text[both ? "polkaPiece.sections.edge" : opens ? "polkaPiece.sections.start" : "polkaPiece.sections.end"])
            .accessibilityValue([sides.before, sides.after].compactMap { $0?.words(text) }.joined(separator: ", "))
            .accessibilityAdjustableAction { way in
                switch way {
                case .increment: marking.move(edge: tick, by: 1, over: bars.moments)
                case .decrement: marking.move(edge: tick, by: -1, over: bars.moments)
                @unknown default: break
                }
            }
            .accessibilityIdentifier(opens ? "ml-section-start" : "ml-section-end")
            .offset(x: at.x - touch / 2, y: at.y - touch / 2)
    }

    private func led(_ phase: PolkaGripTouch.Phase, _ finger: CGPoint) {
        switch phase {
        case .began:
            held = (finger, at)
            marking.take(edge: tick)
        case .moved:
            guard let held, let to = bars.moment(nearest: CGPoint(x: held.ring.x + (finger.x - held.finger.x) / fit, y: held.ring.y + (finger.y - held.finger.y) / fit)) else { return }
            marking.lead(to: to)
        case .ended:
            held = nil
            marking.leave()
        case .cancelled:
            held = nil
            marking.letGo()
        }
    }
}

/// The magnifier over an edge a finger leads (canvas VP-08, VP-09): the notes round it, larger, the line where it will stand in their middle, and at the
/// foot the sections at its two sides.
struct PolkaWholeLens: View {
    let image: UIImage
    /// How large the picture is on the screen.
    let size: CGSize
    /// Where in it the edge stands: the middle of the notes there.
    let at: CGPoint
    /// The addresses of what is before the edge and after it; nil where there is no section.
    let sides: (before: String?, after: String?)

    var body: some View {
        let zoom = PolkaMeasure.wholeLensZoom, foot = PolkaSize.controlCompact, height = PolkaMeasure.wholeLensHeight - foot
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        VStack(spacing: 0) {
            Color.clear.frame(height: height)
                .overlay(alignment: .topLeading) {
                    Image(uiImage: image).resizable().interpolation(.high)
                        .frame(width: size.width * zoom, height: size.height * zoom)
                        .offset(x: PolkaMeasure.wholeLensWidth / 2 - at.x * zoom, y: height / 2 - at.y * zoom)
                }
                .clipped()
            Rectangle().fill(PolkaColor.line).frame(height: PolkaSize.lineWidth)
            HStack(spacing: PolkaSpace.xxl) {
                side(sides.before).frame(maxWidth: .infinity, alignment: .trailing)
                side(sides.after).frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(height: foot - PolkaSize.lineWidth)
        }
        .overlay {
            Capsule().fill(PolkaColor.pencil).frame(width: PolkaMeasure.soundLine).padding(.vertical, PolkaSpace.sm)
        }
        .frame(width: PolkaMeasure.wholeLensWidth, height: PolkaMeasure.wholeLensHeight)
        .background(PolkaColor.page, in: shape)
        .clipShape(shape)
        .overlay { shape.strokeBorder(PolkaColor.controlBorder, lineWidth: PolkaMeasure.controlBorderWidth) }
        .polkaShadow(PolkaShadow.popover)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func side(_ address: String?) -> some View {
        Text(address ?? "").font(PolkaType.handMark.fixedFont).foregroundStyle(PolkaColor.pencil).lineLimit(1)
    }

    /// Where its corner goes on a sheet `sheet` large of which `seen` is in view: over the edge at `at`, else under it, and never past the sides.
    nonisolated static func corner(over at: CGPoint, lines: ClosedRange<CGFloat>, sheet: CGSize, seen: ClosedRange<CGFloat>) -> CGPoint {
        let size = CGSize(width: PolkaMeasure.wholeLensWidth, height: PolkaMeasure.wholeLensHeight), gap = PolkaSpace.lg
        let x = min(max(at.x - size.width / 2, 0), max(sheet.width - size.width, 0))
        let over = lines.lowerBound - gap - size.height
        return CGPoint(x: x, y: over >= seen.lowerBound ? over : lines.upperBound + PolkaSize.touchMin)
    }
}
