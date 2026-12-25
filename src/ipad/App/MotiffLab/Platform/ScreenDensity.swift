import UIKit

/// How many points a screen has to a millimetre.
enum ScreenDensity {
    /// Of the screen the app is on; an external one counts as the large iPads', whose density it does not tell.
    @MainActor static var now: CGFloat {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let screen = (scenes.first { $0.activationState == .foregroundActive } ?? scenes.first)?.screen else { return of(shortSide: 0, scale: 2) }
        return of(shortSide: min(screen.nativeBounds.width, screen.nativeBounds.height), scale: screen.nativeScale)
    }

    /// By the screen's short side in pixels and its pixels to a point, which «More Space» changes: iPadOS does not tell the
    /// density, and only the minis' differs from the other iPads'. The 9.7-inch iPad has a mini's pixels and a larger
    /// screen: counted as a mini it has its panel where its own density would put it.
    static func of(shortSide: CGFloat, scale: CGFloat) -> CGFloat {
        let pixelsPerInch: CGFloat = minis.contains(shortSide) ? 326 : 264
        return pixelsPerInch / scale / millimetresPerInch
    }

    private static let minis: Set<CGFloat> = [1488, 1536]
    private static let millimetresPerInch: CGFloat = 25.4
}
