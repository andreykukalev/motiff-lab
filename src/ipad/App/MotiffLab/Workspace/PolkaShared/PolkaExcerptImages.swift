import SwiftUI

/// The starts of places in notes as pictures (docs/performance.md; review of #1076, MUST 2): a start is engraved once
/// (music-core and Verovio on the core thread, `MusicCore.run`), drawn once by the score's page, the one web view the
/// screen already shows (`excerptPicture`, Scripts/score/ipad-page/page-pictures.ts, as the Pages tab's pictures are),
/// and kept as an image, so a row of a list is an `Image`: scrolling makes no web view and engraves nothing again. No
/// web view of its own: one made for the pictures and called as WebKit said its navigation had ended gave no picture
/// on the iPad (the page's module had not offered its function yet; #1076 and #1077, iPad runs of 22 December). One
/// start is made at a time, so a touch that needs music-core waits behind one small engraving at most. Owned by the
/// screen that lists the places (the piece's session); the pictures go with it.
@MainActor
final class PolkaExcerptImages {
    /// What a picture shows: the piece, its notes as last engraved, the bars (the top staff) and the key.
    struct Key: Hashable, Sendable {
        let piece: Int32
        /// The notes' version (`RenderQueue.engravings` on the piece's screen): the pictures of an older
        /// one are forgotten as the first of a newer one is asked.
        let notes: Int
        let bars: ClosedRange<Int>
        let semitones: Int
        /// Notes music-core wrote for these bars in place of the piece's own (the basses of «Сыграть сразу»); nil: the piece's.
        var written: String?

        /// The bars that show where a place of `bars` starts: its first two, or its one. Every list's row asks by it.
        static func start(of bars: ClosedRange<Int>) -> ClosedRange<Int> {
            bars.lowerBound...min(bars.lowerBound + 1, bars.upperBound)
        }
    }

    /// Each start asked and made: its picture, or nil where it could not be engraved (asked once, too).
    private var made: [Key: UIImage?] = [:]
    private var making: [Key: Task<Void, Never>] = [:]
    /// The start asked last: the next is made after it.
    private var last: Task<Void, Never>?
    /// The score's page, which draws the pictures.
    private let page: ScorePage
    /// Engraves a start; the tests give their own.
    private let engrave: @Sendable (Key) -> PolkaNotesExcerpt?

    init(page: ScorePage, engrave: @escaping @Sendable (Key) -> PolkaNotesExcerpt? = { key in
        key.written.map { PolkaNotesExcerpt.engrave(mei: $0, layout: .start) } ?? PolkaNotesExcerpt.engrave(piece: key.piece, bars: key.bars, layout: .start, semitones: key.semitones)
    }) {
        self.page = page
        self.engrave = engrave
    }

    /// The picture kept for `key`; nil until it is made, and where it could not be.
    func kept(_ key: Key) -> UIImage? {
        made[key] ?? nil
    }

    /// The picture for `key`, made once however many ask and whenever they do; nil where the notes cannot be
    /// engraved, and where the page cannot draw them now (not there yet, or its process ended), which is asked again
    /// by the next row that comes. Changes the pictures kept.
    func image(_ key: Key) async -> UIImage? {
        if made.index(forKey: key) == nil {
            let asked = making[key] ?? start(key)
            await asked.value
        }
        return kept(key)
    }

    /// Starts making the picture for `key` after the one asked before it. Changes the pictures kept.
    private func start(_ key: Key) -> Task<Void, Never> {
        made = made.filter { $0.key.piece != key.piece || $0.key.notes == key.notes }
        let before = last
        let task = Task {
            await before?.value
            if case let .made(image) = await self.make(key) { self.made.updateValue(image, forKey: key) }
            self.making[key] = nil
        }
        making[key] = task
        last = task
        return task
    }

    /// What making a start came to: its picture, or nil for notes that cannot be engraved; or the page did not draw it.
    private enum Outcome {
        case made(UIImage?)
        case notDrawn
    }

    private func make(_ key: Key) async -> Outcome {
        let engrave = self.engrave
        guard let excerpt = await MusicCore.run({ engrave(key) }), excerpt.width > 0, excerpt.height > 0 else { return .made(nil) }
        let scale = max(1, UITraitCollection.current.displayScale)
        let asked: [String: Any] = ["svg": excerpt.svg, "width": excerpt.width, "height": excerpt.height, "scale": Double(scale)]
        let answer = try? await page.call(.excerptPicture, asked)
        return pagePicture(answer, scale: scale).map { Outcome.made($0) } ?? .notDrawn
    }
}

/// The start of a place in notes in a row of a list (canvas F-04, F-12): its picture from `images`, cut at
/// `PolkaMeasure.phraseRowNotes`, or at the room there is (`wide`); until it is made, and where it cannot be, its room stays empty (E-compare-5).
/// Hidden from VoiceOver: the row says what it shows.
struct PolkaExcerptStart: View {
    let images: PolkaExcerptImages
    let key: PolkaExcerptImages.Key
    var wide = false
    /// The key whose picture came while the row stood, so the row is drawn again with it.
    @State private var came: PolkaExcerptImages.Key?

    var body: some View {
        Group {
            if let image = images.kept(key) {
                Image(uiImage: image).accessibilityHidden(true)
            } else {
                Color.clear.frame(height: PolkaSize.touchMin)
            }
        }
        .frame(width: wide ? nil : PolkaMeasure.phraseRowNotes, alignment: .leading)
        .frame(maxWidth: wide ? .infinity : nil, alignment: .leading)
        .clipped()
        .polkaNotesCard(images.kept(key) != nil)
        .task(id: key) {
            guard images.kept(key) == nil else { return }
            _ = await images.image(key)
            came = key
        }
    }
}
