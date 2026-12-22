import SwiftUI
import WebKit

/// The starts of places in notes as pictures (docs/performance.md; review of #1076, MUST 2): a start is engraved once
/// (music-core and Verovio on the core thread, `MusicCore.run`), drawn once by the one web view kept out of sight
/// (PolkaExcerptPainter) and kept as an image, so a row of a list is an `Image`: scrolling makes no web view and
/// engraves nothing again. One start is made at a time, so a touch that needs music-core waits behind one small
/// engraving at most. Owned by the screen that lists the places (the piece's session); the pictures go with it.
@MainActor
final class PolkaExcerptImages {
    /// What a picture shows: the piece, its notes as last engraved, the bars (the top staff), the key and the theme.
    struct Key: Hashable, Sendable {
        let piece: Int32
        /// The notes' version (`ScoreController.notesEngravings` on the piece's screen): the pictures of an older
        /// one are forgotten as the first of a newer one is asked.
        let notes: Int
        let bars: ClosedRange<Int>
        let semitones: Int
        let dark: Bool

        /// The bars that show where a place of `bars` starts: its first two, or its one. Every list's row asks by it.
        static func start(of bars: ClosedRange<Int>) -> ClosedRange<Int> {
            bars.lowerBound...min(bars.lowerBound + 1, bars.upperBound)
        }
    }

    /// Each start asked and made: its picture, or nil where it could not be engraved or drawn (asked once, too).
    private var made: [Key: UIImage?] = [:]
    private var making: [Key: Task<Void, Never>] = [:]
    /// The start asked last: the next is made after it.
    private var last: Task<Void, Never>?
    private var painter: PolkaExcerptPainter?
    /// Engraves a start; the tests give their own.
    private let engrave: @Sendable (Key) -> PolkaNotesExcerpt?

    init(engrave: @escaping @Sendable (Key) -> PolkaNotesExcerpt? = { key in
        PolkaNotesExcerpt.engrave(piece: key.piece, bars: key.bars, layout: .start, semitones: key.semitones)
    }) {
        self.engrave = engrave
    }

    /// The picture kept for `key`; nil until it is made, and where it could not be.
    func kept(_ key: Key) -> UIImage? {
        made[key] ?? nil
    }

    /// The picture for `key`, made once however many ask and whenever they do; nil where the notes cannot be
    /// engraved or drawn. Changes the pictures kept.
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
            let image = await self.make(key)
            self.made.updateValue(image, forKey: key)
            self.making[key] = nil
        }
        making[key] = task
        last = task
        return task
    }

    private func make(_ key: Key) async -> UIImage? {
        let engrave = self.engrave
        guard let excerpt = await MusicCore.run({ engrave(key) }), excerpt.width > 0, excerpt.height > 0 else { return nil }
        let painter = self.painter ?? PolkaExcerptPainter()
        self.painter = painter
        return await painter.picture(of: excerpt, dark: key.dark)
    }
}

/// The one web view that draws excerpts for their pictures: the page a live excerpt shows (`PolkaNotesExcerpt.page`),
/// loaded at the music's own size and asked of WebKit as an image with nothing under the notes. It stands in the
/// app's window under everything (WebKit paints a view only in a window), takes no touch and is hidden from
/// VoiceOver. One picture at a time (PolkaExcerptImages asks so).
@MainActor
final class PolkaExcerptPainter: NSObject, WKNavigationDelegate {
    private let view: WKWebView
    /// Told once the page asked for has loaded, or could not.
    private var loaded: CheckedContinuation<Bool, Never>?

    override init() {
        view = PolkaNotesExcerptView.webView()
        super.init()
        view.navigationDelegate = self
    }

    /// `excerpt` as a picture at its own size in points, in the theme; nil where WebKit could not load or draw it.
    func picture(of excerpt: PolkaNotesExcerpt, dark: Bool) async -> UIImage? {
        view.frame = CGRect(x: 0, y: 0, width: excerpt.width, height: excerpt.height)
        if view.window == nil {
            let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
            (windows.first(where: \.isKeyWindow) ?? windows.first)?.insertSubview(view, at: 0)
        }
        let page = excerpt.page(framed: [], dark: dark)
        let shown = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            loaded = continuation
            view.loadHTMLString(page, baseURL: BundleSchemeHandler.url("Web/"))
        }
        guard shown else { return nil }
        let configuration = WKSnapshotConfiguration()
        configuration.rect = view.bounds
        // In a window WebKit waits for the page's first frame; out of one (no scene yet) no frame comes to wait for.
        configuration.afterScreenUpdates = view.window != nil
        return await withCheckedContinuation { (continuation: CheckedContinuation<UIImage?, Never>) in
            view.takeSnapshot(with: configuration) { image, _ in continuation.resume(returning: image) }
        }
    }

    private func tell(_ shown: Bool) {
        loaded?.resume(returning: shown)
        loaded = nil
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        tell(true)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        tell(false)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        tell(false)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        tell(false)
    }
}

/// The start of a place in notes in a row of a list (canvas F-04, F-12): its picture from `images`, cut at
/// `PolkaMeasure.phraseRowNotes`; until it is made, and where it cannot be, its room stays empty (E-compare-5).
/// Hidden from VoiceOver: the row says what it shows.
struct PolkaExcerptStart: View {
    let images: PolkaExcerptImages
    let key: PolkaExcerptImages.Key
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
        .frame(width: PolkaMeasure.phraseRowNotes, alignment: .leading)
        .clipped()
        .task(id: key) {
            guard images.kept(key) == nil else { return }
            _ = await images.image(key)
            came = key
        }
    }
}
