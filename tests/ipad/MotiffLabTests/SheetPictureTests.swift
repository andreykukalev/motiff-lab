import UIKit
import XCTest

@testable import MotiffLab

/// The picture of a piece's sheet, over its page until that is drawn (SheetPicture, ScoreRest): only where it shows what the page will.
@MainActor
final class SheetPictureTests: XCTestCase {
    private let project = "sheet-picture-test"
    private let size = CGSize(width: 800, height: 600)

    override func tearDown() async throws {
        UserDefaults.standard.removeObject(forKey: KeyChoice.key(project))
        try await super.tearDown()
    }

    private func picture() async throws -> SheetPicture {
        let drawn = UIGraphicsImageRenderer(size: CGSize(width: 2, height: 2)).image { $0.fill(CGRect(x: 0, y: 0, width: 1, height: 1)) }
        let packed = await SheetPicture.packed(drawn, size: size, project: project)
        return try XCTUnwrap(packed)
    }

    func testThePictureComesUnpackedAsItWas() async throws {
        let picture = try await picture()
        let image = try XCTUnwrap(picture.image(for: project))
        XCTAssertEqual(image.size.width, 2, accuracy: 0.01)
    }

    /// The notes' key chosen meanwhile changes what the page shows.
    func testNoPictureOnceTheNotesLookChanged() async throws {
        let picture = try await picture()
        KeyChoice(semitones: 2).keep(project)
        XCTAssertNil(picture.image(for: project))
    }

    /// This iPad's settings (the notes' names, the layers, the hand…) and «Вид страницы» do too.
    func testNoPictureOnceThisIPadsSettingsChanged() async throws {
        await DeviceSettings.shared.update([:])
        let before = DeviceSettings.shared["score.noteNames"]
        let picture = try await picture()
        await DeviceSettings.shared.update(["set": ["id": "score.noteNames", "value": before == "on" ? "off" : "on"]])
        let other = picture.image(for: project)
        await DeviceSettings.shared.update(["set": ["id": "score.noteNames", "value": before]])
        XCTAssertNil(other)
    }

    /// Only at the size it was taken in, so the live page takes its place with no jump.
    func testThePictureFitsOnlyItsSize() {
        XCTAssertTrue(SheetPicture.fits(size, in: CGSize(width: 800.4, height: 600)))
        XCTAssertFalse(SheetPicture.fits(size, in: CGSize(width: 600, height: 800)), "the iPad turned")
    }

    /// A piece opened anew: the picture made ahead stays over the pages just drawn, until the piece stands where it was left.
    func testThePictureOfAPieceOpenedStaysUntilItStandsAsLeft() async throws {
        let rest = ScoreRest()
        rest.opens(with: try await picture(), project: project)
        XCTAssertNotNil(rest.picture)
        rest.drawn()
        XCTAssertNotNil(rest.picture, "drawn at its top still")
        rest.arrived()
        XCTAssertNil(rest.picture)
    }

    /// Aside, the page iPadOS took away is not drawn again until the piece comes back; on the screen it is at once.
    func testAPageLostAsideWaitsForThePiece() {
        let score = ScoreController()
        score.scorePage = RecordingScorePage()
        XCTAssertTrue(score.rest.pageLost(), "in view it is loaded again")
        score.away = true
        XCTAssertFalse(score.rest.pageLost())
        XCTAssertTrue(score.rest.asleep)
        score.away = false
        score.rest.comesBack()
        XCTAssertFalse(score.rest.asleep)
    }
}
