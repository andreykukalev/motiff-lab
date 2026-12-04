import SwiftUI

/// Where «Гриф» draws in its room (the mockup g3-fretboard): the strings' names down the left, the open strings before
/// the nut, the frets from the nut at one width each, their numbers under the strings, the 1st string at the top.
struct FretboardLayout: Equatable {
    let size: CGSize
    let strings: Int
    let frets: Int

    /// The room the strings' names take at the left, and the fret numbers under the strings.
    static var names: CGFloat { CGFloat.ds("s-6") }
    static var numbers: CGFloat { CGFloat.ds("s-6") }
    /// The open strings' column before the nut, as a share of a fret.
    static let openShare: CGFloat = 0.8

    var fretWidth: CGFloat { max(1, size.width - Self.names) / (CGFloat(frets) + Self.openShare) }
    var nut: CGFloat { Self.names + Self.openShare * fretWidth }
    /// The dots' radius: within a fret and between two strings, no bigger than the kit's control.
    var radius: CGFloat { min(fretWidth, stringGap, CGFloat.ds("h-touch") / 2) * 0.42 }
    var top: CGFloat { min(fretWidth, CGFloat.ds("h-touch")) * 0.5 }
    var stringGap: CGFloat { max(1, size.height - Self.numbers - 2 * top) / CGFloat(max(1, strings - 1)) }

    /// The middle of a fret counted from the nut, the open strings' column for 0.
    func x(_ fret: Int) -> CGFloat {
        fret == 0 ? nut - Self.openShare * fretWidth / 2 : nut + (CGFloat(fret) - 0.5) * fretWidth
    }

    /// A fret's wire, from the nut (0 is the nut).
    func wire(_ fret: Int) -> CGFloat {
        nut + CGFloat(fret) * fretWidth
    }

    func y(_ string: Int) -> CGFloat {
        top + CGFloat(string - 1) * stringGap
    }

    /// The spot a tap at `point` lands on: the nearest whose middle is within a fingertip (`h-touch`), or within its dot
    /// where dots stand closer; nil beside them (E-guitar-11).
    func spot(at point: CGPoint, of board: FretboardFrame) -> FretboardFrame.Spot? {
        let reach = max(radius, CGFloat.ds("h-touch") / 2)
        return board.spots
            .map { ($0, hypot(x(board.fromNut($0.position)) - point.x, y($0.position.string) - point.y)) }
            .filter { $0.1 <= reach }
            .min { $0.1 < $1.1 }?.0
    }
}

/// The board itself, drawn on a canvas from `FretboardFrame` with the kit's colours: the frets and the strings in the
/// ink, the inlays, the capo where it is set with the frets behind it shaded, each place a note takes as a dot with its
/// fret from the capo (the tablature's number) or with «Пальцы» its finger (`FretboardFrame.label`), a note sounding
/// filled with the accent. Equal by its frame, so it is drawn again only when what it shows changes, not with every
/// report of the playhead.
struct FretboardBoard: View, Equatable {
    let board: FretboardFrame
    /// A tap, with the place it lands on (nil beside the places); what it selects is the drawer's.
    let pick: (FretboardFrame.Spot?) -> Void

    static func == (lhs: FretboardBoard, rhs: FretboardBoard) -> Bool {
        lhs.board == rhs.board
    }

    /// The frets with an inlay: one dot, or two at the octaves.
    private static let inlays = [3, 5, 7, 9, 15, 17, 19, 21]
    private static let octaves = [12, 24]

    var body: some View {
        GeometryReader { area in
            let layout = FretboardLayout(size: area.size, strings: board.tuning.count, frets: board.frets)
            Canvas { context, _ in draw(in: &context, layout) }
                .contentShape(Rectangle())
                .onTapGesture { point in pick(layout.spot(at: point, of: board)) }
        }
    }

    private func draw(in context: inout GraphicsContext, _ layout: FretboardLayout) {
        let strings = board.tuning.count
        guard strings > 0 else { return }
        let top = layout.y(1)
        let bottom = layout.y(strings)
        if board.capo > 0 {
            context.fill(Path(CGRect(x: layout.nut, y: top, width: layout.x(board.capo) - layout.nut, height: bottom - top)), with: .color(Color.ds("hairline")))
        }
        let inlay = Color.ds("hairline-strong")
        for fret in Self.inlays where fret <= board.frets {
            context.dot(CGPoint(x: layout.x(fret), y: (top + bottom) / 2), radius: layout.radius / 2.2, inlay)
        }
        for fret in Self.octaves where fret <= board.frets {
            context.dot(CGPoint(x: layout.x(fret), y: top + (bottom - top) / 4), radius: layout.radius / 2.2, inlay)
            context.dot(CGPoint(x: layout.x(fret), y: bottom - (bottom - top) / 4), radius: layout.radius / 2.2, inlay)
        }
        drawFrets(&context, layout, top: top, bottom: bottom)
        for string in 1...strings {
            context.line(from: CGPoint(x: layout.nut, y: layout.y(string)), to: CGPoint(x: layout.wire(board.frets), y: layout.y(string)), Color.ds("ink-2"), width: CGFloat.ds("stroke-icon") * (0.5 + CGFloat(string) / 6))
            context.label(board.stringName(string), at: CGPoint(x: FretboardLayout.names / 2, y: layout.y(string)), "ink-3")
        }
        if board.capo > 0 {
            let width = layout.radius * 1.2
            let bar = CGRect(x: layout.x(board.capo) - width / 2, y: top - layout.radius, width: width, height: bottom - top + 2 * layout.radius)
            context.fill(Path(roundedRect: bar, cornerRadius: width / 2), with: .color(Color.ds("ink-2")))
        }
        for spot in board.spots {
            let middle = CGPoint(x: layout.x(board.fromNut(spot.position)), y: layout.y(spot.position.string))
            context.dot(middle, radius: layout.radius, Color.ds(spot.lit ? "accent" : "surface-2"))
            context.stroke(Path(ellipseIn: CGRect(x: middle.x - layout.radius, y: middle.y - layout.radius, width: 2 * layout.radius, height: 2 * layout.radius)),
                           with: .color(Color.ds(spot.lit ? "accent" : "ink-2")), lineWidth: CGFloat.ds("stroke-icon"))
            context.label(board.label(spot), at: middle, spot.lit ? "on-accent" : "ink")
        }
    }

    /// The nut, the wires and their numbers, counted from the capo as the tablature counts them; none behind the capo.
    private func drawFrets(_ context: inout GraphicsContext, _ layout: FretboardLayout, top: CGFloat, bottom: CGFloat) {
        context.line(from: CGPoint(x: layout.nut, y: top), to: CGPoint(x: layout.nut, y: bottom), Color.ds("ink"), width: CGFloat.ds("stroke-icon") * 2.5)
        guard board.frets > 0 else { return }
        for fret in 1...board.frets {
            context.line(from: CGPoint(x: layout.wire(fret), y: top), to: CGPoint(x: layout.wire(fret), y: bottom), Color.ds("hairline-strong"), width: CGFloat.ds("stroke-icon"))
            if fret > board.capo {
                context.label(String(fret - board.capo), at: CGPoint(x: layout.x(fret), y: bottom + FretboardLayout.numbers / 2 + layout.radius / 2), "ink-3")
            }
        }
    }
}

/// Drawing on a board's canvas, the one way «Гриф» and a chord's diagram (GuitarCards.swift) draw: a filled dot, a
/// line, a word in the kit's caption type.
extension GraphicsContext {
    func dot(_ middle: CGPoint, radius: CGFloat, _ colour: Color) {
        fill(Path(ellipseIn: CGRect(x: middle.x - radius, y: middle.y - radius, width: 2 * radius, height: 2 * radius)), with: .color(colour))
    }

    func line(from start: CGPoint, to end: CGPoint, _ colour: Color, width: CGFloat) {
        var path = Path()
        path.move(to: start)
        path.addLine(to: end)
        stroke(path, with: .color(colour), lineWidth: width)
    }

    func label(_ words: String, at point: CGPoint, _ colour: String) {
        draw(Text(words).font(DSType.caption.token.font).foregroundStyle(Color.ds(colour)), at: point)
    }
}
