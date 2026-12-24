import UIKit
import WebKit
import XCTest

@testable import MotiffLab

/// The score's page in the app's own web view on screen, for the tests of what the page draws. The test holds the window
/// for as long as it calls the page.
@MainActor
enum ScorePageOnScreen {
    /// The page once it offers `command`.
    static func offering(_ command: PageCommand) async throws -> (page: ScorePage, window: UIWindow) {
        let view = ScorePageSpare.make()
        view.frame = CGRect(x: 0, y: 0, width: 1024, height: 1366)
        let window = UIWindow(frame: view.frame)
        window.addSubview(view)
        window.isHidden = false
        view.load(URLRequest(url: BundleSchemeHandler.url("Web/score.html")))
        // The first web view of a run can take a while on a CI runner, as WebKit starts its processes.
        for _ in 0..<300 {
            if (try? await view.evaluateJavaScript("typeof window.motiff?.\(command.rawValue)")) as? String == "function" {
                return (WebScorePage(view), window)
            }
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        throw URLError(.resourceUnavailable)
    }
}
