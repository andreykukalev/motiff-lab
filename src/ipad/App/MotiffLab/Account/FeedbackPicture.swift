import UIKit

/// The picture a message may carry, made small enough for the server. Drawn anew, it keeps nothing a photo's file says of
/// where and when it was taken.
enum FeedbackPicture {
    /// Enough to read the notes of a whole screen.
    private static let longestSide: CGFloat = 2400

    static func jpeg(of image: UIImage) -> Data? {
        let longest = max(image.size.width, image.size.height) * image.scale
        guard longest > 0 else { return nil }
        let share = min(1, longestSide / longest) * image.scale
        let size = CGSize(width: image.size.width * share, height: image.size.height * share)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let drawn = UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        return [0.8, 0.6, 0.4, 0.2].lazy.compactMap { drawn.jpegData(compressionQuality: $0) }
            .first { $0.count <= FeedbackMessage.largestPicture }
    }
}
