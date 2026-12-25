import UIKit

/// The whole piece's picture and where its bars lie in it: engraved off the main thread, drawn once by the score's page
/// (`wholePicture`, ipad-page/page-whole-piece.ts), which leaves out the notes hidden on it (`ClosedNotes`). Engraved again
/// only for other notes, another key or another room; drawn again for other notes hidden too. The screen's for as long as
/// it is open (`PolkaPlacesBeside.picture`), so the whole piece shown again is there at once.
@MainActor
final class PolkaWholePicture: ObservableObject {
    struct Key: Equatable {
        let piece: Int32
        /// The notes' version (`RenderQueue.engravings`).
        let notes: Int
        let semitones: Int
        let room: CGSize
        /// The notes hidden on the score's page now, by id.
        var hidden: Set<String> = []

        /// What the engraving is for: hiding notes engraves nothing again.
        var engraving: Key { Key(piece: piece, notes: notes, semitones: semitones, room: room) }
    }

    struct Drawn {
        let image: UIImage
        let size: CGSize
        let bars: PolkaWholeBars
        /// The notes it leaves out.
        let hidden: Set<String>
    }

    /// The picture last made; nil until there is one, and while one of another width is made.
    @Published private(set) var drawn: Drawn?
    /// It could not be made.
    @Published private(set) var failed = false
    /// What `drawn` was made for.
    private var made: Key?
    /// The piece as last engraved, and for what.
    private var laid: (key: Key, engraved: PolkaWholeEngraving)?

    /// The picture while it leaves out every note of `hidden`: one that shows a note hidden since is never shown.
    func shown(hiding hidden: Set<String>) -> Drawn? {
        drawn.flatMap { hidden.isSubset(of: $0.hidden) ? $0 : nil }
    }

    /// Makes the picture for `key` with the score's `page`, once. Changes `drawn` and `failed`.
    func make(_ key: Key, page: ScorePage) async {
        guard key.room.width > 0, key.room.height > 0, key != made else { return }
        let mark = PolkaSpeed.begin(PolkaSpeed.wholePicture)
        (made, failed) = (nil, false)
        if drawn?.size.width != key.room.width { drawn = nil }
        if laid?.key != key.engraving {
            let engraved = await MusicCore.run { PolkaWholeEngraving.engrave(piece: key.piece, semitones: key.semitones, room: key.room) }
            guard !Task.isCancelled else { return }
            laid = engraved.map { (key.engraving, $0) }
        }
        let now: Drawn? = if let laid { await Self.draw(laid.engraved, for: key, page: page) } else { nil }
        guard !Task.isCancelled else { return }
        drawn = now
        failed = now == nil
        made = failed ? nil : key
        guard now != nil else { return }
        DispatchQueue.main.async {
            PolkaSpeed.end(PolkaSpeed.wholePicture, mark)
            ProbeCounts.shared.mark("whole")
        }
    }

    private static func draw(_ engraved: PolkaWholeEngraving, for key: Key, page: ScorePage) async -> Drawn? {
        let timemap = (try? JSONSerialization.jsonObject(with: Data(engraved.timemap.utf8))) ?? []
        let scale = Double(max(1, UITraitCollection.current.displayScale))
        let asked: [String: Any] = ["svg": engraved.svg, "timemap": timemap, "width": Double(key.room.width), "scale": scale]
        guard let answer = try? await page.call(.wholePicture, asked) as? [String: Any], let image = pagePicture(answer["picture"]),
              let height = (answer["height"] as? NSNumber)?.doubleValue, let bars = PolkaWholeBars(answer: answer["bars"]) else { return nil }
        return Drawn(image: image, size: CGSize(width: key.room.width, height: height), bars: bars, hidden: key.hidden)
    }
}
