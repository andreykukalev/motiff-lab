import UIKit
import XCTest

/// A picture of the screen as it is now, `name`d with the walk's appearance: attached to the test and, when the pictures
/// are asked for, written to SCREENS_DIR (`Walk.shot`, `Walk.failed`).
@MainActor
struct ScreenPicture {
    let name: String
    /// The app's window lies in landscape at the moment of the picture (a journey may turn the iPad).
    let landscape: Bool

    func take(for test: XCTestCase) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        test.add(attachment)
        if let folder = ProcessInfo.processInfo.environment["SCREENS_DIR"], !folder.isEmpty {
            let url = URL(fileURLWithPath: folder).appendingPathComponent("\(name).png")
            do { try upright(screenshot.image).write(to: url) } catch { print("SCREEN-WRITE \(url.path): \(error)") }
        }
        print("SCREEN \(name)")
    }

    /// The screen comes in the device's portrait pixels; in landscape (left) it is turned so the picture reads upright.
    private func upright(_ image: UIImage) -> Data {
        guard landscape, let cg = image.cgImage else { return image.pngData() ?? Data() }
        let turned = UIImage(cgImage: cg, scale: 1, orientation: .left)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: turned.size, format: format).pngData { _ in turned.draw(at: .zero) }
    }
}
