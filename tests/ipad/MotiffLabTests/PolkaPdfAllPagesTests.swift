import PDFKit
import XCTest

@testable import MotiffLab

/// All the pages of a PDF at once (canvas PD-04, PD-05).
@MainActor
final class PolkaPdfAllPagesTests: XCTestCase {
    func testToFivePagesStandInOneRowAndMoreByEight() {
        let five = PolkaPdfGrid(count: 5, width: 1_194)
        XCTAssertTrue(five.single)
        XCTAssertEqual([five.page, five.gap, CGFloat(five.columns)], [196, 30, 5], "PD-04")
        let many = PolkaPdfGrid(count: 48, width: 1_194)
        XCTAssertFalse(many.single)
        XCTAssertEqual([many.page, many.gap, CGFloat(many.columns)], [112, 26, 8], "PD-05")
        XCTAssertEqual(PolkaPdfGrid(count: 48, width: 1_376).columns, 8, "never more")
        XCTAssertEqual(PolkaPdfGrid(count: 6, width: 1_194).columns, 8)
    }

    /// Upright, in half and in a third of the screen, and beside a panel: as many as fit, none smaller than PD-05's.
    func testInANarrowerRoomTheListKeepsThePagesLargeEnough() {
        let upright = PolkaPdfGrid(count: 5, width: 834)
        XCTAssertTrue(upright.single)
        XCTAssertEqual(upright.page, (834 - 48 - 4 * 30) / 5, accuracy: 0.1)
        for width in [818, 744, 590, 375, 320] as [CGFloat] {
            for count in [1, 5, 48] {
                let grid = PolkaPdfGrid(count: count, width: width)
                XCTAssertGreaterThanOrEqual(grid.page, PolkaMeasure.pdfPagesSmall, "\(count) at \(width)")
                XCTAssertLessThanOrEqual(CGFloat(grid.columns) * (grid.page + grid.gap) - grid.gap, width, "\(count) at \(width)")
            }
        }
    }

    func testTheListDoesNotOpenBeforeThePagesAreRead() {
        let session = PolkaPdfSession(piece: OpenPiece(id: 0, title: "Scan", pages: [], timemap: "", isDocument: true))
        session.contents.toggle(session.pdf)
        XCTAssertFalse(session.contents.open)
    }

    /// A picture is the printed page at its proportions, its top at the top.
    func testAPictureIsThePrintedPage() async throws {
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 200, height: 300))
        let data = renderer.pdfData { context in
            context.beginPage()
            UIColor.black.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 200, height: 150))
        }
        let pictures = try XCTUnwrap(PDFDocument(data: data).flatMap(PdfPictures.init))
        let drawn = await pictures.picture(1, size: CGSize(width: 20, height: 30), scale: 1)
        let picture = try XCTUnwrap(drawn?.cgImage)
        XCTAssertEqual([picture.width, picture.height], [20, 30])
        XCTAssertLessThan(try grey(picture, 10, 5), 10, "the ink of the upper half")
        XCTAssertGreaterThan(try grey(picture, 10, 25), 245, "the paper of the lower")
        let none = await pictures.picture(2, size: CGSize(width: 20, height: 30), scale: 1)
        XCTAssertNil(none, "no such page")
    }

    /// How light a point of a picture is, 0 to 255.
    private func grey(_ picture: CGImage, _ x: Int, _ y: Int) throws -> UInt8 {
        let context = try XCTUnwrap(CGContext(data: nil, width: picture.width, height: picture.height, bitsPerComponent: 8,
                                              bytesPerRow: picture.width, space: CGColorSpaceCreateDeviceGray(),
                                              bitmapInfo: CGImageAlphaInfo.none.rawValue))
        context.draw(picture, in: CGRect(x: 0, y: 0, width: picture.width, height: picture.height))
        let pixels = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
        return pixels[y * picture.width + x]
    }
}
