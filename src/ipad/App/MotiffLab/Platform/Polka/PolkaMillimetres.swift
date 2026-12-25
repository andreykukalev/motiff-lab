import CoreGraphics

/// A length of the screen's glass, which the kit gives in millimetres where the eye decides and not the finger
/// (`size.notes-width-min`): another number of points on each iPad.
struct PolkaMillimetres: Equatable {
    let value: CGFloat

    init(_ value: CGFloat) { self.value = value }

    /// So many points on a screen that has `density` of them to a millimetre (`ScreenDensity`).
    func points(_ density: CGFloat) -> CGFloat { value * density }
}
