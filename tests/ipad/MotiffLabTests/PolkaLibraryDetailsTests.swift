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

    func testAnUntouchedTitleOfThePlayersIsKeptWhateverTheFileIsCalled() {
        XCTAssertEqual(PolkaLibraryDetails.kept("My waltz", players: "My waltz", file: "My waltz"), "My waltz")
        XCTAssertNil(PolkaLibraryDetails.kept("scan 12", players: "My waltz", file: "scan 12"), "taken back to the file's")
        XCTAssertNil(PolkaLibraryDetails.kept("", players: "My waltz", file: "scan 12"))
        XCTAssertEqual(PolkaLibraryDetails.kept("Waltz in A", players: "My waltz", file: "My waltz"), "Waltz in A")
        XCTAssertNil(PolkaLibraryDetails.kept("scan 12", players: nil, file: "scan 12"), "a title nobody gave is not fixed as the player's")
    }
}
