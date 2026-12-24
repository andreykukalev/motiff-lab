import UIKit

/// The whole piece's picture and where its bars lie in it: engraved off the main thread, drawn once by the score's page
/// (`wholePicture`, ipad-page/page-whole-piece.ts), and made again only for other notes, another key or another room. The
/// screen's for as long as it is open (`PolkaPlacesBeside.picture`), so the whole piece shown again is there at once.
@MainActor
final class PolkaWholePicture: ObservableObject {
    struct Key: Equatable {
        let piece: Int32
        /// The notes' version (`RenderQueue.engravings`).
        let notes: Int
        let semitones: Int
        let room: CGSize
    }

    struct Drawn {
        let image: UIImage
        let size: CGSize
        let bars: PolkaWholeBars
    }

    /// The picture last made; nil until there is one, and while one of another width is made.
    @Published private(set) var drawn: Drawn?
    /// It could not be made.
    @Published private(set) var failed = false
    /// What `drawn` was made for.
    private var made: Key?

    /// Makes the picture for `key` with the score's `page`, once. Changes `drawn` and `failed`.
    func make(_ key: Key, page: ScorePage) async {
        guard key.room.width > 0, key.room.height > 0, key != made else { return }
        (made, failed) = (nil, false)
        if drawn?.size.width != key.room.width { drawn = nil }
        let engraved = await MusicCore.run { PolkaWholeEngraving.engrave(piece: key.piece, semitones: key.semitones, room: key.room) }
        guard !Task.isCancelled else { return }
        let now: Drawn? = if let engraved { await Self.draw(engraved, width: key.room.width, page: page) } else { nil }
        guard !Task.isCancelled else { return }
        drawn = now
        failed = now == nil
        made = failed ? nil : key
    }

    private static func draw(_ engraved: PolkaWholeEngraving, width: CGFloat, page: ScorePage) async -> Drawn? {
        let timemap = (try? JSONSerialization.jsonObject(with: Data(engraved.timemap.utf8))) ?? []
        let scale = Double(max(1, UITraitCollection.current.displayScale))
        let asked: [String: Any] = ["svg": engraved.svg, "timemap": timemap, "width": Double(width), "scale": scale]
        guard let answer = try? await page.call(.wholePicture, asked) as? [String: Any], let image = pagePicture(answer["picture"]),
              let height = (answer["height"] as? NSNumber)?.doubleValue, let bars = PolkaWholeBars(answer: answer["bars"]) else { return nil }
        return Drawn(image: image, size: CGSize(width: width, height: height), bars: bars)
    }
}
