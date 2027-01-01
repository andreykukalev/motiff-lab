import XCTest
@testable import MotiffLab

/// The picture of a message fits what the server takes, whatever was chosen from Photos.
final class FeedbackPictureTests: XCTestCase {
    func testALargePhotoIsMadeSmaller() throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let photo = UIGraphicsImageRenderer(size: CGSize(width: 4800, height: 3600), format: format).image { context in
            UIColor.orange.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 4800, height: 3600))
        }
        let jpeg = try XCTUnwrap(FeedbackPicture.jpeg(of: photo))
        XCTAssertLessThanOrEqual(jpeg.count, FeedbackMessage.largestPicture)
        XCTAssertEqual(jpeg.prefix(3), Data([0xFF, 0xD8, 0xFF]))
        XCTAssertEqual(UIImage(data: jpeg)?.size, CGSize(width: 2400, height: 1800))
    }
}
