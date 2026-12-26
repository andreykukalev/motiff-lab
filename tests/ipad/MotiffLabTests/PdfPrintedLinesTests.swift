import PDFKit
import XCTest
@testable import MotiffLab

/// Which bars the printed lines of a PDF have and where on the paper they lie (#1352): the pure parts of «PDF | Ноты» keeping
/// the line in view.
@MainActor
final class PdfPrintedLinesTests: XCTestCase {
    /// Two pages, three lines on the first and two on the second.
    private let printed = PdfPrintedLines(starts: [0, 1000, 2500, 4000, 5000], pages: PageMap(starts: [0, 4000]))

    func testAPlaceIsOnThePrintedLineThatHasIt() {
        typealias Line = PdfPrintedLines.Line
        XCTAssertEqual([printed.count(on: 1), printed.count(on: 2), printed.count(on: 3)], [3, 2, 0])
        XCTAssertEqual(printed.line(holding: 1000), Line(page: 1, number: 1), "its first note")
        XCTAssertEqual(printed.line(holding: 2499), Line(page: 1, number: 1), "and its last")
        XCTAssertEqual(printed.line(holding: 9000), Line(page: 2, number: 1))
        XCTAssertNil(PdfPrintedLines(starts: [], pages: PageMap(starts: [0])).line(holding: 0))
    }

    /// A bar torn over two lines begins on the line before, so a line is told by its middle.
    func testALineIsToldToTheNotesByItsMiddle() {
        XCTAssertEqual(printed.middle(of: .init(page: 1, number: 1)), 1750)
        XCTAssertEqual(printed.middle(of: .init(page: 1, number: 2)), 3250, "to the next page's first line")
        XCTAssertEqual(printed.middle(of: .init(page: 2, number: 1)), 5000, "the last line has no end told")
        XCTAssertNil(printed.middle(of: .init(page: 2, number: 2)))
    }

    // MARK: - The staves on the paper

    private func stave(_ top: CGFloat, _ height: CGFloat = 0.03, across: CGFloat = 1) -> PdfStaves.Stave {
        PdfStaves.Stave(top: top, bottom: top + height, across: across)
    }

    private func tops(_ staves: [PdfStaves.Stave], count: Int) -> [CGFloat]? {
        PdfStaves.lines(staves, count: count)?.map(\.top)
    }

    func testTheStavesOfAPageArePartedIntoItsLines() {
        let piano = [0.1, 0.16, 0.4, 0.46].map { stave($0) }
        XCTAssertEqual(tops(piano, count: 2), [0.1, 0.4], "two staves to a line")
        XCTAssertEqual(tops([stave(0.02, across: 0.4)] + piano, count: 2), [0.1, 0.4], "a title in heavy letters is no staff")
        XCTAssertEqual(tops([stave(0.02, 0.01)] + piano, count: 2), [0.1, 0.4], "nor is a beam")
        XCTAssertEqual(tops(piano.dropLast() + [stave(0.46, across: 0.4)], count: 2), [0.1, 0.4], "a short last line is one")
        XCTAssertEqual(tops([0.1, 0.16, 0.22, 0.5, 0.56].map { stave($0) }, count: 2), [0.1, 0.5], "uneven: parted where the page is whitest")
        XCTAssertNil(tops([stave(0.1)], count: 2), "fewer staves than lines: nothing is told")
        XCTAssertNil(tops(piano, count: 0))
    }

    /// Two staves of five lines on a page 160 by 1000 dots, the second askew by a dot in each strip, as a scan's.
    func testStavesAreSeenOnAScanALittleAskew() {
        let width = 160, height = 1000
        var grey = [UInt8](repeating: 255, count: width * height)
        for line in 0..<5 {
            for column in 0..<width {
                grey[(100 + line * 6) * width + column] = 0
                grey[(300 + line * 6 + column / 10) * width + column] = 0
            }
        }
        let staves = PdfStaves.staves(grey, width: width)
        XCTAssertEqual(staves.count, 2)
        XCTAssertEqual(staves.first?.top ?? 0, 0.1, accuracy: 0.003)
        XCTAssertEqual(staves.first?.bottom ?? 0, 0.124, accuracy: 0.003)
        XCTAssertEqual(staves.last.map { ($0.top + $0.bottom) / 2 } ?? 0, 0.32, accuracy: 0.005)
        XCTAssertEqual(PdfStaves.staves([UInt8](repeating: 255, count: width * height), width: width), [], "a page with no music")
    }

    /// A page as the seed prints it: ten staves of 24 points, 75 apart from 50 down, on 842.
    func testTheLinesOfAPrintedPageAreRead() async throws {
        let saved = await PdfSeed.saveWithNotes(pages: 1, language: "en")
        let file = try XCTUnwrap(saved)
        addTeardownBlock { try? FileManager.default.removeItem(at: file) }
        let piece = try await OpenPiece.open(fileName: file.lastPathComponent, data: Data(contentsOf: file), language: "en").get()
        addTeardownBlock { @MainActor in _ = MusicCore.close(piece: piece.id) }
        let pdf = PdfController()
        await pdf.load(piece: piece.id, beside: true, text: UIText.current)
        let pictures = try XCTUnwrap(pdf.document.flatMap(PdfPictures.init))
        let lines = await pictures.lines(ofPage: 1, count: 5)
        let read = try XCTUnwrap(lines)
        XCTAssertEqual(read.count, 5)
        for (index, line) in read.enumerated() {
            XCTAssertEqual(line.top * 842, CGFloat(50 + index * 150), accuracy: 6, "line \(index + 1)")
            XCTAssertEqual(line.bottom * 842, CGFloat(50 + index * 150 + 99), accuracy: 6, "line \(index + 1)")
        }
        let none = await pictures.lines(ofPage: 2, count: 5)
        XCTAssertNil(none, "no such page")
    }
}
