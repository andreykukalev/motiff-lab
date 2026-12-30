import CoreGraphics

/// The piece across its map: `length` of it (ticks, pages, a recording's time) over `width` from `from`.
struct PolkaMapTrack: Equatable {
    let length: Double
    let from: CGFloat
    let width: CGFloat

    /// The track in a map `across` wide, its insets from the sides.
    init(length: Double, across: CGFloat, leading: CGFloat, trailing: CGFloat) {
        self.length = max(length, .ulpOfOne)
        from = leading
        width = max(across - leading - trailing, 1)
    }

    var end: CGFloat { from + width }

    func x(_ at: Double) -> CGFloat {
        from + width * CGFloat(min(max(at / length, 0), 1))
    }

    /// Where a finger `x` across stands, past an end too, for a frame held there.
    func at(_ x: CGFloat) -> Double {
        Double((x - from) / width) * length
    }

    /// So many points as a length of the piece.
    func length(of points: CGFloat) -> Double {
        Double(points / width) * length
    }
}

/// A window taken by the finger and led along what it looks at (kit rules, «Карта пьесы»): the map's frame, the thumb of the sheet's
/// scroll strip. Taken inside, it stays under the finger where it was taken and does not jump; touched beside, its middle comes there.
struct PolkaGrip: Equatable {
    /// How far into the window the finger stands.
    private let into: Double
    /// The finger came down on the window: it has nowhere to go until the finger moves.
    let inside: Bool

    /// The finger comes down `at`; a window narrower than `least` is taken as if it were as wide about its middle.
    init(at: Double, window: Range<Double>, least: Double) {
        let width = window.upperBound - window.lowerBound
        let more = max(least - width, 0) / 2
        inside = (window.lowerBound - more)...(window.upperBound + more) ~= at
        into = inside ? at - window.lowerBound : width / 2
    }

    /// The window `width` long with the finger `at`, whole within `length`.
    func window(at: Double, width: Double, length: Double) -> Range<Double> {
        let start = min(max(at - into, 0), max(length - width, 0))
        return start..<(start + width)
    }
}
