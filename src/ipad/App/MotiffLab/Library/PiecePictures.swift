import UIKit

/// The pictures of «Продолжить» (spec library-on-call §3): what the room of each recent piece showed as the player left it
/// (`PieceRoom.picture`), one JPEG per project file in this app's Caches, a folder for each environment's folder, kept only on
/// this iPad and never sent anywhere. A piece without one (not taken yet, or cleared by iPadOS) shows its kind's icon.
@MainActor
enum PiecePictures {
    private static let cache = NSCache<NSString, UIImage>()

    /// Where the picture of the project file `file` of the environment's `folder` is kept.
    static func url(_ file: String, folder: URL) -> URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        return caches.appendingPathComponent("Continue", isDirectory: true)
            .appendingPathComponent(folder.lastPathComponent, isDirectory: true)
            .appendingPathComponent(file + ".jpg")
    }

    /// Keeps `image` as the picture of the project file `file`, in place of the one before.
    static func keep(_ image: UIImage, for file: String, folder: URL) {
        let url = url(file, folder: folder)
        guard let data = image.jpegData(compressionQuality: 0.75) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
        cache.setObject(image, forKey: url.path as NSString)
    }

    /// The picture of the project file `file`, or nil.
    static func image(for file: String, folder: URL) -> UIImage? {
        let url = url(file, folder: folder)
        if let kept = cache.object(forKey: url.path as NSString) { return kept }
        guard let image = UIImage(contentsOfFile: url.path) else { return nil }
        cache.setObject(image, forKey: url.path as NSString)
        return image
    }

    /// Removes the picture of the project file `file` (the piece was deleted or its file has gone).
    static func remove(_ file: String, folder: URL) {
        let url = url(file, folder: folder)
        cache.removeObject(forKey: url.path as NSString)
        try? FileManager.default.removeItem(at: url)
    }
}
