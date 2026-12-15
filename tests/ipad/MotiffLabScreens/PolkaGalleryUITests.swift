import UIKit
import XCTest

/// The kit «Полка»'s gallery (Platform/Polka/PolkaGallery.swift, Debug builds only), launched with `-ml-polka-gallery`:
/// every section of components opened by its segment and pictured, the popover opened over its button. Landscape and
/// light always; portrait and the dark theme as well when the pictures are asked for (SCREENS_DIR), as the walk does.
@MainActor
final class PolkaGalleryUITests: XCTestCase {
    private static let sections = ["Кнопки", "Полка", "Выбор", "Карточки", "Панель", "Окна", "Текст"]

    func testLandscape() throws { try gallery(.landscapeLeft, dark: false) }

    func testPortrait() throws {
        try picturesAsked()
        try gallery(.portrait, dark: false)
    }

    func testLandscapeDark() throws {
        try picturesAsked()
        try gallery(.landscapeLeft, dark: true)
    }

    func testPortraitDark() throws {
        try picturesAsked()
        try gallery(.portrait, dark: true)
    }

    private func picturesAsked() throws {
        guard let folder = ProcessInfo.processInfo.environment["SCREENS_DIR"], !folder.isEmpty else {
            throw XCTSkip("portrait and the dark theme are pictured when the pictures are asked for (SCREENS_DIR)")
        }
    }

    private func gallery(_ orientation: UIDeviceOrientation, dark: Bool) throws {
        XCUIDevice.shared.orientation = orientation
        defer { XCUIDevice.shared.orientation = .portrait }
        let walk = Walk(tag: "polka-" + (orientation.isLandscape ? "land" : "port") + (dark ? "-dark" : ""), dark: dark, test: self)
        walk.launch(["-ml-polka-gallery", "-ml-polka-theme", dark ? "dark" : "light"])
        defer { walk.app.terminate() }
        try walk.need(walk.button(Self.sections[0]), "the gallery's sections", timeout: 10)
        for section in Self.sections {
            try walk.press(walk.button(section), "the gallery's section «\(section)»")
            XCTAssertTrue(walk.button(section).isSelected, "«\(section)» is read as chosen")
            walk.shot("polka-\(section)")
            if section == "Окна" {
                try walk.press(walk.button("Ещё: пьеса и настройки"), "the popover's button")
                walk.shot("polka-popover")
                // Away from the popover, under the samples: a touch outside closes it, as the system's popover does.
                walk.app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)).tap()
            }
        }
    }
}
