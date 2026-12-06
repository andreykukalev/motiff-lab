import UIKit
import XCTest

@testable import MotiffLab

/// The switch of views made quick (v1.12 switch-speed, the lead's decision 3): the notes' last picture shown on the way
/// back from the PDF until the page lands, only where it is the page the way back lands on, the bar's switch showing the
/// view picked from the press, and the score page made ahead for the next notes.
@MainActor
final class NotesPictureTests: XCTestCase {
    private let file = URL(fileURLWithPath: "/tmp/notes-picture-test.motiff")
    private let project = "notes-picture-test"
    private let size = CGSize(width: 800, height: 600)

    override func tearDown() async throws {
        NotesPicture.forget()
        UserDefaults.standard.removeObject(forKey: KeyChoice.key(project))
        try await super.tearDown()
    }

    /// The notes of `file` as the library opens them, at `landing`.
    private func piece(_ landing: Landing?) throws -> OpenPiece {
        var piece = OpenPiece(id: 7, title: "Nocturne", pages: [], timemap: "")
        piece.file = file
        piece.landing = landing
        piece.own = try XCTUnwrap(PieceSummary(answer: #"{"project": {"id": "\#(project)"}}"#))
        return piece
    }

    private func keep(dark: Bool = false) {
        NotesPicture.keep(UIImage(), size: size, file: file, project: project, dark: dark)
    }

    func testThePictureShowsComingBackByThePdfsSwitch() throws {
        keep()
        NotesPicture.expect(file)
        let picture = try XCTUnwrap(NotesPicture.take(for: piece(.kept)), "back to the view kept by the PDF's switch")
        XCTAssertTrue(picture.fits(size, dark: false))
        XCTAssertNil(NotesPicture.take(for: try piece(.kept)), "given once: the next screen starts without it")
    }

    /// Opened again another way (the PDF's notes just recognised, a reopen in place), the notes may differ from it.
    func testNoPictureWhereThePdfsSwitchDidNotOpenTheNotes() throws {
        keep()
        XCTAssertNil(NotesPicture.take(for: try piece(.kept)))
        keep()
        NotesPicture.expect(file)
        XCTAssertNil(NotesPicture.take(for: try piece(.tick(0))), "not to the view kept: the page lands elsewhere")
    }

    /// The Notes' key chosen on the PDF («Инструмент») changes what the page shows: no picture of the notes before.
    func testNoPictureOnceTheNotesLookChanged() throws {
        keep()
        KeyChoice(semitones: 2).keep(project)
        NotesPicture.expect(file)
        XCTAssertNil(NotesPicture.take(for: try piece(.kept)))
    }

    /// This iPad's settings changed on the PDF (its Settings: even bars, the layers, the hand…) change what the page shows:
    /// no picture of the notes before.
    func testNoPictureOnceThisIPadsSettingsChanged() async throws {
        await DeviceSettings.shared.update([:])
        let before = DeviceSettings.shared["score.evenBars"]
        let back = try piece(.kept)
        keep()
        await DeviceSettings.shared.update(["set": ["id": "score.evenBars", "value": before == "on" ? "off" : "on"]])
        NotesPicture.expect(file)
        let taken = NotesPicture.take(for: back)
        await DeviceSettings.shared.update(["set": ["id": "score.evenBars", "value": before]])
        XCTAssertNil(taken)
    }

    /// The notes opened again from the PDF («Сделать рабочими», Undo, the first notes heard: `reopenHere`) or in a new
    /// language changed, or may have: the next switch back shows no picture of them before (E-switch-3).
    func testNoPictureOnceTheNotesOpenAgainFromThePdf() async throws {
        var pdfPiece = OpenPiece(id: Int32.max, title: "Nocturne", pages: [], timemap: "")
        pdfPiece.file = file
        var opened = 0
        keep()
        await PdfScreen(piece: pdfPiece, openRead: { _, _ in opened += 1 }).reopenHere()
        XCTAssertEqual(opened, 1, "opened again in the PDF's place")
        NotesPicture.expect(file)
        XCTAssertNil(NotesPicture.take(for: try piece(.kept)), "«Сделать рабочими», Undo, the first notes heard")

        keep()
        let reopen = await PdfScreen(piece: pdfPiece).handOverForLanguage()
        _ = ClosedPieces.take(pdfPiece.id)
        XCTAssertNotNil(reopen)
        NotesPicture.expect(file)
        XCTAssertNil(NotesPicture.take(for: try piece(.kept)), "a new language")
    }

    /// Only at the size and in the theme it was taken in, so the live page replaces it with no jump.
    func testThePictureFitsOnlyItsSizeAndTheme() throws {
        keep(dark: true)
        NotesPicture.expect(file)
        let picture = try XCTUnwrap(NotesPicture.take(for: piece(.kept)))
        XCTAssertTrue(picture.fits(CGSize(width: 800.4, height: 600), dark: true))
        XCTAssertFalse(picture.fits(size, dark: false), "another theme")
        XCTAssertFalse(picture.fits(CGSize(width: 600, height: 800), dark: true), "the iPad turned")
    }

    /// The screen made coming back holds the picture until its pages land, then lets it go.
    func testTheScreenHoldsThePictureUntilThePagesLand() throws {
        keep()
        NotesPicture.expect(file)
        let workspace = ScoreWorkspace(piece: try piece(.kept))
        XCTAssertNotNil(workspace.score.picture)
        workspace.score.land()
        XCTAssertNil(workspace.score.picture)
        XCTAssertEqual(workspace.score.webView.alpha, 1)
    }

    /// Switched away again before the notes landed (E-switch-4): no place is read from pages the player has not seen, so
    /// the view kept stays the one they were landing on, and no picture of them is kept.
    func testPagesNotLandedKeepNoPlaceAndNoPicture() async throws {
        keep()
        let workspace = ScoreWorkspace(piece: try piece(nil))
        workspace.score.rendered = true
        workspace.score.webView.alpha = 0
        let place = await workspace.score.viewPlace()
        XCTAssertNil(place)
        keep()
        await workspace.score.keepPicture()
        NotesPicture.expect(file)
        XCTAssertNil(NotesPicture.take(for: try piece(.kept)), "the picture before goes too")
    }

    /// The bar shows PDF chosen from the press until the PDF is on screen (the lead's decision 3), and the notes again where
    /// the switch did not happen.
    func testTheSwitchShowsThePdfChosenWhileItOpens() async {
        var piece = OpenPiece(id: 7, title: "Nocturne", pages: [], timemap: "")
        piece.other = OtherView(file: file, pages: PageMap(starts: [0]))
        let workspace = ScoreWorkspace(piece: piece)
        var asked: String?
        await workspace.showPdf { _ in asked = workspace.viewAsked }
        XCTAssertEqual(asked, PdfScreen.documentView, "PDF chosen in the bar while the switch runs")
        XCTAssertNil(workspace.viewAsked, "the notes chosen again once it has run")
    }

    // MARK: - The score page made ahead

    /// A "ready" the page said before a score took it is told as the score takes it (`PageRelay.attach`), so the page made
    /// ahead draws the notes at once; a page not ready yet is not.
    func testAReadyBeforeThePageWasTakenIsTold() {
        _ = ScoreWebView.takePage()
        let score = ScoreController()
        XCTAssertFalse(score.pageReady, "its own page, made now, is still loading")
        PageRelay().attach(score)
        XCTAssertFalse(score.pageReady)
        let relay = PageRelay()
        relay.ready = true
        relay.attach(score)
        XCTAssertTrue(score.pageReady)
    }

    /// One page waits at most (`prewarm` keeps the one waiting, E-switch-7), and it is taken once (`takePage`).
    func testOnePageWaitsAtMostAndIsTakenOnce() throws {
        _ = ScoreWebView.takePage()
        XCTAssertNil(ScoreWebView.spare)
        ScoreWebView.prewarm()
        let waiting = try XCTUnwrap(ScoreWebView.spare)
        ScoreWebView.prewarm()
        XCTAssertTrue(ScoreWebView.spare === waiting, "a second prewarm keeps the one waiting")
        XCTAssertTrue(ScoreWebView.takePage() === waiting)
        XCTAssertNil(ScoreWebView.spare, "taken: the next score makes its own until a score lands")
    }
}
