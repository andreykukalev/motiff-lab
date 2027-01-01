import XCTest

@testable import MotiffLab

/// The name and the extension come from the build's settings (Config/Base.xcconfig), and a text says the name in the place of `{app}`.
final class AppIdentityTests: XCTestCase {
    func testTheNameAndTheExtensionAreTheBuildsOwn() {
        XCTAssertFalse(AppIdentity.name.isEmpty)
        XCTAssertFalse(AppIdentity.fileExtension.isEmpty)
        XCTAssertFalse(AppIdentity.name.contains("$("), "a setting left unread")
    }

    func testATextSaysTheAppsName() {
        for language in ["ru", "en"] {
            let said = UIText(language: language)["polkaPiece.readOnly.update"]
            XCTAssertTrue(said.contains(AppIdentity.name), said)
            XCTAssertFalse(said.contains("{app}"), said)
        }
    }
}
