import UIKit
import WebKit
import XCTest

@testable import MotiffLab

/// The switch of views made quick (v1.12 switch-speed, the lead's decision 3): the notes' last picture shown on the way
/// back from the PDF until the page lands, only where it is the page the way back lands on, taken off the switch's way,
/// and the bar's switch showing the view picked from the press.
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

    func off_testThePictureShowsComingBackByThePdfsSwitch() throws {
        keep()
        NotesPicture.expect(file)
        let picture = try XCTUnwrap(NotesPicture.take(for: piece(.kept)), "back to the view kept by the PDF's switch")
        XCTAssertTrue(picture.fits(size, dark: false))
        XCTAssertNil(NotesPicture.take(for: try piece(.kept)), "given once: the next screen starts without it")
    }

    /// Opened again another way (the PDF's notes just recognised, a reopen in place), the notes may differ from it.
    func off_testNoPictureWhereThePdfsSwitchDidNotOpenTheNotes() throws {
        keep()
        XCTAssertNil(NotesPicture.take(for: try piece(.kept)))
        keep()
        NotesPicture.expect(file)
        XCTAssertNil(NotesPicture.take(for: try piece(.tick(0))), "not to the view kept: the page lands elsewhere")
    }

    /// The Notes' key chosen on the PDF (its shelf's «Тональность» since v1.13) changes what the page shows: no picture of the notes before.
    func off_testNoPictureOnceTheNotesLookChanged() throws {
        keep()
        KeyChoice(semitones: 2).keep(project)
        NotesPicture.expect(file)
        XCTAssertNil(NotesPicture.take(for: try piece(.kept)))
    }

    /// This iPad's settings changed on the PDF (its Settings: even bars, the layers, the hand…) change what the page shows:
    /// no picture of the notes before.
    func off_testNoPictureOnceThisIPadsSettingsChanged() async throws {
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

    /// Only at the size and in the theme it was taken in, so the live page replaces it with no jump.
    func off_testThePictureFitsOnlyItsSizeAndTheme() throws {
        keep(dark: true)
        NotesPicture.expect(file)
        let picture = try XCTUnwrap(NotesPicture.take(for: piece(.kept)))
        XCTAssertTrue(picture.fits(CGSize(width: 800.4, height: 600), dark: true))
        XCTAssertFalse(picture.fits(size, dark: false), "another theme")
        XCTAssertFalse(picture.fits(CGSize(width: 600, height: 800), dark: true), "the iPad turned")
    }

    /// The picture is not waited for (run 47620071158: waiting held the way to the PDF ~0.5 s): one that comes once the
    /// notes were forgotten (the PDF left, the notes opened again) or back already is not kept, so no later switch shows it.
    func off_testAPictureThatComesAfterTheNotesWereForgottenIsNotKept() async throws {
        let window = UIWindow(frame: CGRect(origin: .zero, size: size))
        let webView = WKWebView(frame: window.bounds)
        window.addSubview(webView)
        window.isHidden = false
        defer { window.isHidden = true }
        webView.loadHTMLString("<!doctype html><p>Nocturne</p>", baseURL: nil)
        ProbeCounts.shared.begin()
        NotesPicture.keep(of: webView, file: file, project: project, dark: false)
        NotesPicture.forget()
        // WebKit answers on a later turn of the main queue: the switch went on meanwhile.
        let start = Date()
        while !ProbeCounts.shared.phaseLine().contains("snapped"), !ProbeCounts.shared.phaseLine().contains("snapfailed"),
              Date().timeIntervalSince(start) < 5 {
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        NotesPicture.expect(file)
        XCTAssertNil(NotesPicture.take(for: try piece(.kept)))
    }
}
