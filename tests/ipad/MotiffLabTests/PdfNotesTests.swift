import PDFKit
import XCTest
@testable import MotiffLab

/// PDF | Notes whole whenever both views are on the iPad (#495 BUG-02), and a PDF's pages resting below the top strip
/// where the notes' pages do (#495 UX-12).
final class PdfNotesTests: XCTestCase {
    /// A piece's summary as music-core's answers carry it (`project`, contract 4).
    private func summary(_ project: String) throws -> PieceSummary {
        try XCTUnwrap(PieceSummary(answer: #"{"project": \#(project)}"#))
    }

    /// A project a newer version saved opens read-only in either view (project file 18): the answer says so, else it saves.
    func testAProjectOfANewerVersionIsReadOnlyAndOthersAreNot() throws {
        XCTAssertTrue(try summary(#"{"id": "p_4", "hasNotes": true, "document": true, "readOnly": true}"#).readOnly)
        XCTAssertFalse(try summary(#"{"id": "p_5", "hasNotes": true, "document": true}"#).readOnly)
    }

    func testAFileWithNotesAndAPdfIsItsOwnOtherViewWhateverTheShelfSays() throws {
        let file = URL(fileURLWithPath: "/shelf/Silent Ocean.motiff.json")
        let own = try summary(#"{"id": "p_1", "hasNotes": true, "document": true, "documentPages": [0, 7680]}"#)
        // The library has no line for the file under this URL: the PDF view showed only «PDF» then.
        let other = try XCTUnwrap(OtherView.of(file, own: own, in: [:]), "the PDF of a piece with notes offers its notes")
        XCTAssertEqual(other.project, "p_1", "the PDF's «Инструмент» and «Тональность» keep the choice for these Notes (v1.10, v1.13)")
        XCTAssertEqual(other.file, file, "the same file in its other view")
        XCTAssertEqual(other.pages.start(of: 2), 7680)
        var stale = own
        stale.hasNotes = false
        stale.documentPages = []
        XCTAssertEqual(OtherView.of(file, own: own, in: [file: stale])?.pages.start(of: 2), 7680, "nor does a line read before the notes")
        XCTAssertNil(OtherView.of(file, in: [:]), "with neither, there is no other view")

        let pdfOnly = try summary(#"{"id": "p_2", "hasNotes": false, "document": true}"#)
        XCTAssertNil(OtherView.of(file, own: pdfOnly, in: [:]), "a PDF with no notes yet: no switch, Recognise instead")
        // Notes whose PDF is linked in a folder (version 0.5): the file holds no PDF, so the switch goes through Sources.
        let linked = try summary(#"{"id": "p_3", "hasNotes": true, "document": false}"#)
        XCTAssertNil(OtherView.of(file, own: linked, in: [:]))
    }

    func testNotesReadIntoAPieceOfTheirOwnStillFindTheirPdf() throws {
        // Notes read between 2026-11-05 and 2026-11-07 name the PDF piece; their own word finds it on the shelf too.
        let notesFile = URL(fileURLWithPath: "/shelf/Nocturne.motiff.json")
        let pdfFile = URL(fileURLWithPath: "/shelf/Nocturne PDF.motiff.json")
        let notes = try summary(#"{"id": "p_notes", "hasNotes": true, "readFrom": "p_pdf", "readFromPages": [0, 5760]}"#)
        let pdf = try summary(#"{"id": "p_pdf", "hasNotes": false, "document": true}"#)
        XCTAssertEqual(OtherView.of(notesFile, own: notes, in: [pdfFile: pdf])?.file, pdfFile)
        XCTAssertEqual(OtherView.of(notesFile, own: notes, in: [pdfFile: pdf])?.pages.start(of: 2), 5760)
    }

    /// Pages with no notes (a title page, one left unread) have a tick each before the next's: they lead to that one.
    func testAPageWithoutNotesLeadsToTheNextThatHasThem() {
        let titled = PageMap(starts: [0, 1, 7680])
        XCTAssertEqual([1, 2, 3].map(titled.start(of:)), [0, 0, 7680], "from the first note")
        XCTAssertEqual([0, 100, 7680].map(titled.page(of:)), [2, 2, 3])
        let gap = PageMap(starts: [0, 5000, 9998, 9999, 10000])
        XCTAssertEqual([2, 3, 4, 5, 9].map(gap.start(of:)), [5000, 10000, 10000, 10000, 10000])
        XCTAssertEqual([9000, 9998, 10000].map(gap.page(of:)), [2, 5, 5])
    }

    @MainActor
    func testAPdfLinkedHereIsOfferedFromTheScoresFirstFrame() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("PdfNotesTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let own = try summary(#"""
        {"id": "p_1", "hasNotes": true, "document": false, "originals": [{"id": "src_pdf", "kind": "pdf", "fileName": "Santiago.pdf",
         "sha256": "\#(String(repeating: "a", count: 64))", "kept": "link", "inFile": false, "held": [{"device": "ipad"}]}]}
        """#)
        XCTAssertFalse(OriginalsController(opened: own, folder: folder).canOpenLinkedPdf, "no link on this iPad: no PDF to offer")
        let link = OriginalLink(
            bookmark: Data(), fileName: "Santiago.pdf", sha256: String(repeating: "a", count: 64), linkedAt: Date(), folderId: "f1", path: "Santiago.pdf"
        )
        OriginalLinks.save(link, project: "p_1", original: "src_pdf", in: folder)
        // Before `load` has asked music-core again: the switch has its PDF at once, and keeps it.
        XCTAssertTrue(OriginalsController(opened: own, folder: folder).canOpenLinkedPdf, "linked here: PDF | Notes is whole at once")
        var changed = link
        changed.changed = true
        OriginalLinks.save(changed, project: "p_1", original: "src_pdf", in: folder)
        XCTAssertFalse(OriginalsController(opened: own, folder: folder).canOpenLinkedPdf, "the file in the folder is another one now")
        XCTAssertFalse(OriginalsController().canOpenLinkedPdf, "nothing said yet, nothing offered")
    }

    /// A page photographed again loads the PDF again (`PhotoReadingPanel`): the pages' view shows the PDF loaded, at that
    /// page, not the pages it showed before, where the ink and the bookmarks' tabs would no longer be drawn.
    @MainActor
    func testAPdfLoadedAgainIsShownInPlaceOfThePagesShown() throws {
        let shown = try XCTUnwrap(PDFDocument(data: ScanSupport.scannedPdf(pages: 3)))
        let again = try XCTUnwrap(PDFDocument(data: ScanSupport.scannedPdf(pages: 3)))
        let pages = BarPdfView(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
        pages.document = shown
        pages.show(shown, at: 2)
        XCTAssertTrue(pages.document === shown, "the document shown stays as it is")
        pages.show(again, at: 2)
        XCTAssertTrue(pages.document === again, "the PDF loaded again is the one shown")
    }
}
