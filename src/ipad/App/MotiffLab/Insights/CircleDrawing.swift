import SwiftUI

/// The drawing itself, in the web card's units: a square 236 across, the circle's centre in the middle. With `functions`
/// (Piece DNA, testing item 30) the sectors take the colours of the harmonic functions around the key, far keys paler,
/// and each chord's dot the colour of what it does.
struct CircleDrawing: View {
    let circle: KeyCircle
    let chosen: Fact.Place?
    var functions = false
    /// The key the open piece starts in (the Reference), outlined in ink, dotted when it is assumed.
    var piece: PieceMark?
    /// A tap on a place of the rings: its position and whether on the minors' ring (`place(at:in:)`); nil where the circle
    /// takes no taps (Insights, Piece DNA), so a tap goes on to what holds it.
    var picked: ((_ position: Int, _ minor: Bool) -> Void)?

    /// A key outlined on the circle: its place, its ring and whether it is assumed.
    struct PieceMark: Equatable {
        var position: Int
        var minor: Bool
        var inferred: Bool
    }

    private static let outer = 100.0, middle = 66.0, inner = 36.0, step = 30.0

    var body: some View {
        GeometryReader { size in
            let unit = size.size.width / 236
            let centre = CGPoint(x: size.size.width / 2, y: size.size.height / 2)
            ZStack {
                ForEach(circle.sectors, id: \.position) { sector in
                    ring(sector.position, minor: false, unit: unit, centre: centre)
                    ring(sector.position, minor: true, unit: unit, centre: centre)
                    label(sector.major, at: point(sector.position, 84, unit, centre), size: 11 * unit, weight: 600, colour: "ink")
                    label(sector.minor, at: point(sector.position, 57, unit, centre), size: 8.5 * unit, weight: 400, colour: "ink")
                    label(sector.signature, at: point(sector.position, 28, unit, centre), size: 7 * unit, weight: 400, colour: "ink-2")
                }
                if let piece {
                    SectorShape(position: piece.position, inner: (piece.minor ? Self.inner : Self.middle) * unit,
                                outer: (piece.minor ? Self.middle : Self.outer) * unit, centre: centre)
                        .stroke(Color.ds("ink"), style: StrokeStyle(lineWidth: 1.6 * unit, dash: piece.inferred ? [4 * unit, 3 * unit] : []))
                        .accessibilityHidden(true)
                }
                ForEach(chordAngles()) { entry in
                    let on = chosen == entry.chord.place
                    let radius = entry.chord.minor ? 43.0 : 108.0
                    let at = point(degrees: entry.angle, radius, unit, centre)
                    Circle()
                        .fill(Color.ds(functions ? Self.functionColour(entry.chord.function) : on ? "accent" : "ink"))
                        .overlay(Circle().strokeBorder(Color.ds("ink"), lineWidth: functions && on ? 2 * unit : 0))
                        .frame(width: 12 * unit, height: 12 * unit)
                        .position(at)
                    label(String(entry.chord.number), at: at, size: 8 * unit, weight: 600, colour: functions || !on ? "paper" : "on-accent")
                }
            }
            .overlay {
                if let picked {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { location in
                            if let place = Self.place(at: location, in: size.size) { picked(place.position, place.minor) }
                        }
                }
            }
        }
    }

    /// The place and ring under a tap, in the drawing's units (236 across, the minors between 36 and 66 from the centre,
    /// the majors between 66 and 100); nil outside the rings.
    static func place(at point: CGPoint, in size: CGSize) -> (position: Int, minor: Bool)? {
        guard size.width > 0 else { return nil }
        let unit = size.width / 236
        let dx = Double((point.x - size.width / 2) / unit), dy = Double((point.y - size.height / 2) / unit)
        let radius = (dx * dx + dy * dy).squareRoot()
        guard radius >= 36, radius <= 100 else { return nil }
        var degrees = atan2(dx, -dy) * 180 / .pi
        if degrees < 0 { degrees += 360 }
        return (Int((degrees + 15) / 30) % 12, radius < 66)
    }

    @ViewBuilder private func ring(_ position: Int, minor: Bool, unit: CGFloat, centre: CGPoint) -> some View {
        let shape = SectorShape(position: position, inner: (minor ? Self.inner : Self.middle) * unit, outer: (minor ? Self.middle : Self.outer) * unit, centre: centre)
        let isKey = position == circle.position && minor == circle.minor
        let isRunnerUp = position == circle.runnerUpPosition && minor == circle.runnerUpMinor
        let near = circle.neighbourPositions.contains(position)
        let zone = position < circle.zones.count ? circle.zones[position] : "near"
        if functions {
            shape.fill(Color.ds(Self.zoneColour(zone))).opacity(zone == "far" ? 0.7 : 1)
        } else {
            shape.fill(Color.ds(isKey ? "accent-tint-strong" : near ? "surface" : "surface-2"))
        }
        shape.stroke(
            Color.ds(isKey ? (functions ? "fn-t" : "accent") : isRunnerUp ? "ink-2" : "hairline-strong"),
            style: StrokeStyle(
                lineWidth: (isKey ? (functions ? 2 : 1.6) : isRunnerUp ? 1.2 : 0.6) * unit,
                dash: isKey && circle.certainty != "detected" ? [4 * unit, 3 * unit] : isRunnerUp ? [2 * unit, 2 * unit] : []))
    }

    /// The token a place takes from how it stands from the key.
    static func zoneColour(_ zone: String) -> String {
        switch zone {
        case "tonic": "fn-t-tint"
        case "dominant": "fn-d-tint"
        case "subdominant": "fn-s-tint"
        case "far": "surface"
        default: "surface-2"
        }
    }

    /// The token of a harmonic function: "tonic", "subdominant" or "dominant"; ink for none.
    static func functionColour(_ function: String) -> String {
        switch function {
        case "tonic": "fn-t"
        case "subdominant": "fn-s"
        case "dominant": "fn-d"
        default: "ink"
        }
    }

    private func label(_ words: String, at: CGPoint, size: CGFloat, weight: Int, colour: String) -> some View {
        Text(words)
            .font(DesignTokens.font(weight: weight, size: max(size, 6)))
            .foregroundStyle(Color.ds(colour))
            .fixedSize()
            .position(at)
            .accessibilityHidden(true)
    }

    /// A chord where it is drawn: the angle of its dot.
    private struct Placed: Identifiable {
        var chord: KeyCircle.Chord
        var angle: Double
        var id: Int { chord.number }
    }

    /// The chords on their sectors; several on one sector sit side by side within it.
    private func chordAngles() -> [Placed] {
        var result: [Placed] = []
        var groups: [String: [KeyCircle.Chord]] = [:]
        var order: [String] = []
        for chord in circle.chords {
            let key = "\(chord.position)-\(chord.minor)"
            if groups[key] == nil { order.append(key) }
            groups[key, default: []].append(chord)
        }
        for key in order {
            let chords = groups[key] ?? []
            for (index, chord) in chords.enumerated() {
                let spread = chords.count == 1 ? 0 : (Double(index) - Double(chords.count - 1) / 2) * (Self.step * 0.8 / Double(chords.count))
                result.append(Placed(chord: chord, angle: Double(chord.position) * Self.step + spread))
            }
        }
        return result
    }

    private func point(_ position: Int, _ radius: Double, _ unit: CGFloat, _ centre: CGPoint) -> CGPoint {
        point(degrees: Double(position) * Self.step, radius, unit, centre)
    }

    private func point(degrees: Double, _ radius: Double, _ unit: CGFloat, _ centre: CGPoint) -> CGPoint {
        let angle: Double = degrees * .pi / 180
        let length = radius * Double(unit)
        let x: Double = length * sin(angle), y: Double = length * cos(angle)
        return CGPoint(x: centre.x + CGFloat(x), y: centre.y - CGFloat(y))
    }
}

/// One place of a ring: from 15° before its centre to 15° after, between two radii, 0° at the top, clockwise.
private struct SectorShape: Shape {
    let position: Int
    let inner: CGFloat
    let outer: CGFloat
    let centre: CGPoint

    func path(in rect: CGRect) -> Path {
        let middle = Double(position) * 30
        let angles: [Double] = stride(from: middle - 15, through: middle + 15, by: 2.5).map { $0 * .pi / 180 }
        func at(_ angle: Double, _ radius: CGFloat) -> CGPoint {
            let length = Double(radius)
            let x: Double = length * sin(angle), y: Double = length * cos(angle)
            return CGPoint(x: centre.x + CGFloat(x), y: centre.y - CGFloat(y))
        }
        var path = Path()
        path.move(to: at(angles[0], outer))
        for angle in angles.dropFirst() { path.addLine(to: at(angle, outer)) }
        for angle in angles.reversed() { path.addLine(to: at(angle, inner)) }
        path.closeSubpath()
        return path
    }
}
