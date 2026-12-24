import XCTest

@testable import MotiffLab

/// The modes of version 0.5 (product spec interaction-modes) and their keys. Who writes, selects and scrolls
/// in each mode is InputRules' (StylusTests); the one playback position of 0.5.2 is tested in PlaybackPositionTests.
final class ModesTests: XCTestCase {
    func off_testTheModesAreTheWebAppsWithItsKeys() {
        XCTAssertEqual(InteractionMode.allCases, [.navigate, .select, .edit, .pen])
        XCTAssertEqual(InteractionMode.allCases.map(\.key), ["h", "s", "e", "p"])
    }
}
