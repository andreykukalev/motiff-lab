import XCTest

/// The part of its window a launch lays the app out in, from the top left (ScreensHook.window), for the sizes the runner's
/// one iPad does not have.
@MainActor
enum WindowPart {
    private static let key = "-ml-screens-window"

    static func arguments(_ width: Int, _ height: Int) -> [String] { [key, "\(width)x\(height)"] }

    /// A place of the running app by its share of what the app is laid out in: that part, or the whole window.
    static func spot(_ share: CGVector, of app: XCUIApplication) -> XCUICoordinate {
        let size = asked(app.launchArguments) ?? app.windows.firstMatch.frame.size
        return app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: size.width * share.dx, dy: size.height * share.dy))
    }

    private static func asked(_ arguments: [String]) -> CGSize? {
        guard let index = arguments.firstIndex(of: key) else { return nil }
        let sides = arguments[index + 1].split(separator: "x").compactMap { Double($0) }
        return CGSize(width: sides[0], height: sides[1])
    }
}
