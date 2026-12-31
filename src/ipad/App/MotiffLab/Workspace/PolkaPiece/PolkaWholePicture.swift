import UIKit

/// The whole piece's picture and where its bars lie in it: the lines of the notes on the screen, small, in columns, drawn by
/// the score's page (`wholePicture`, ipad-page/page-whole-piece.ts), which leaves out the notes hidden on it
/// (`ClosedNotes`). Nothing is laid out for it, so its lines are the notes'; made again only as the pages, the columns or the
/// hidden notes change. The screen's for as long as it is open (`PolkaPlacesBeside.picture`), so the whole piece shown again
/// is there at once.
@MainActor
final class PolkaWholePicture: ObservableObject {
    struct Key: Equatable {
        let piece: Int32
        /// Of which drawing of the notes' pages (`ScoreController.PagesInView.layout`).
        let layout: Int
        let sheet: Sheet
        /// The notes hidden on the score's page now, by id.
        var hidden: Set<String> = []
    }

    /// How the lines stand (canvas B-07, P-06; kit rules, «Вся пьеса»): three columns with the iPad on its side, two upright, at
    /// the kit's scale of the page as the upright iPad shows it across, the same either way.
    struct Sheet: Equatable {
        /// How wide the notes' page is, in points.
        let page: Double
        let columns: Int

        init(landscape: Bool, screen: CGSize) {
            page = Double(min(screen.width, screen.height)) * PolkaBehavior.wholePieceScale
            columns = landscape ? PolkaMeasure.wholePieceColumns : PolkaMeasure.wholePieceColumnsUpright
        }

        /// The sheet as the page takes it: over a line there is room for a phrase's bracket, over a column's first one for the name
        /// that stands on it too, under a line for the dots of the work and a place's name on them.
        var fields: [String: Any] {
            ["page": page, "columns": columns, "gap": Double(PolkaSize.wholePieceGap), "between": Double(PolkaSpace.md),
             "over": Double(PolkaSpace.md), "under": Double(PolkaSpace.md), "above": Double(PolkaSpace.lg)]
        }
    }

    struct Drawn {
        let image: UIImage
        let size: CGSize
        let bars: PolkaWholeBars
        /// The numbers of the lines' first bars and of the endings, which a phrase's bracket goes round.
        var numbers: [CGRect] = []
        /// The notes it leaves out.
        let hidden: Set<String>
    }

    /// The picture last made; nil until there is one.
    @Published private(set) var drawn: Drawn?
    /// It could not be made.
    @Published private(set) var failed = false
    /// Where the picture stands in the window, whatever part of it is in view; nil until it is on the screen again (`PolkaPlacesBeside.showWhole`).
    var sheet: CGRect?
    /// The part of the window it is seen in.
    var room = CGRect.zero
    /// What `drawn` was made for.
    private var made: Key?

    /// The picture while it leaves out every note of `hidden`: one that shows a note hidden since is never shown.
    func shown(hiding hidden: Set<String>) -> Drawn? {
        drawn.flatMap { hidden.isSubset(of: $0.hidden) ? $0 : nil }
    }

    /// Makes the picture for `key` with the score's `page`, once. Changes `drawn` and `failed`.
    func make(_ key: Key, page: ScorePage) async {
        guard key.sheet.page > 0, key != made else { return }
        let mark = PolkaSpeed.begin(PolkaSpeed.wholePicture)
        (made, failed) = (nil, false)
        let now = await Self.draw(key, page: page)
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

    private static func draw(_ key: Key, page: ScorePage) async -> Drawn? {
        let scale = Double(max(1, UITraitCollection.current.displayScale))
        guard let answer = try? await page.call(.wholePicture, key.sheet.fields.merging(["scale": scale]) { $1 }) as? [String: Any],
              let image = pagePicture(answer["picture"]), let width = (answer["width"] as? NSNumber)?.doubleValue,
              let height = (answer["height"] as? NSNumber)?.doubleValue, let bars = PolkaWholeBars(answer: answer["bars"]) else { return nil }
        return Drawn(image: image, size: CGSize(width: width, height: height), bars: bars, numbers: PolkaWholeBars.rects(answer["numbers"]), hidden: key.hidden)
    }
}
