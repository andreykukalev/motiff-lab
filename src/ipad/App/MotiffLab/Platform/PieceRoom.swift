import UIKit

/// The room between the strips of the piece on screen (`Strips`), and a picture of what it shows (spec library-on-call §3):
/// the card of «Продолжить» shows the page as the player left it. Taken only on this iPad, as the player opens the library
/// or the app goes to the background, and never sent anywhere.
enum PieceRoom {
    /// The room in the window's points, as `Strips` last laid it out (on the main thread); nil before a piece was shown.
    static var frame: CGRect?

    /// What the room shows now, `width` points wide at most, drawn from the window as it is on screen; nil before a piece was
    /// shown or without a window.
    @MainActor
    static func picture(width: CGFloat = 320) -> UIImage? {
        guard let frame, frame.width > 1, frame.height > 1, let window = keyWindow else { return nil }
        let scale = min(1, width / frame.width)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        format.opaque = true
        let size = CGSize(width: (frame.width * scale).rounded(), height: (frame.height * scale).rounded())
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            let drawn = CGRect(x: -frame.minX * scale, y: -frame.minY * scale, width: window.bounds.width * scale, height: window.bounds.height * scale)
            window.drawHierarchy(in: drawn, afterScreenUpdates: false)
        }
    }

    /// The window of the app's active scene.
    @MainActor
    private static var keyWindow: UIWindow? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        return scene?.keyWindow ?? scene?.windows.first
    }
}
