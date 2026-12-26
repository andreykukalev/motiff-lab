import XCTest

@testable import MotiffLab

/// «Сведения о пьесе»: the title its file gives never takes the place of the player's own (#1377, E-polka-library-13).
@MainActor
final class PolkaLibraryDetailsTests: XCTestCase {
    func testThePlayersTitleIsNeverTakenForTheFiles() {
        XCTAssertTrue(PolkaLibraryDetails.isFiles("Waltz", thought: "Waltz", players: nil))
        XCTAssertFalse(PolkaLibraryDetails.isFiles("Waltz", thought: "Waltz", players: "Waltz"), "the player's, though the file is named so")
        XCTAssertFalse(PolkaLibraryDetails.isFiles("Waltz in A", thought: "Waltz", players: nil), "typed before the file was read")
    }
}
