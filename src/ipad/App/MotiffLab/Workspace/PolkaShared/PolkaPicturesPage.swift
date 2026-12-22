import SwiftUI
import WebKit

/// The page that draws starts of places in notes as pictures where no score is on the screen (the library's list of a
/// label's places): a small web view of `Web/pictures.html`, which offers the score page's `excerptPicture` alone
/// (Scripts/score/ipad-page/page-pictures.ts) in the theme it was loaded in, and the pictures it draws (`images`). It
/// stands in the screen that lists the places (`PolkaPicturesPageView`), showing nothing: a web view in no window
/// answered no picture on the iPad (#1076, iPad runs of 22 December). On a piece's own screen the score's page draws
/// instead (`PolkaPieceSession.excerpts`). Not for anything else of the score page.
@MainActor
final class PolkaPicturesPage: NSObject, ObservableObject, WKNavigationDelegate {
    let view = PolkaNotesExcerptView.webView()
    /// The starts this page draws, each made once while it stands.
    let images: PolkaExcerptImages
    /// The theme the page was last loaded in; nil before the first.
    private var dark: Bool?
    private var loaded = false
    /// The calls that wait for the page to load.
    private var waiting: [CheckedContinuation<Void, Never>] = []

    /// `images` makes the pictures over the page given; the tests give their own engraving.
    init(images: @MainActor (ScorePage) -> PolkaExcerptImages = { PolkaExcerptImages(page: $0) }) {
        let port = Port()
        self.images = images(port)
        super.init()
        port.owner = self
        view.navigationDelegate = self
    }

    /// Loads the page in the theme, unless it stands in it. Calls made meanwhile wait for it.
    func load(dark: Bool) {
        guard self.dark != dark else { return }
        self.dark = dark
        loaded = false
        view.load(URLRequest(url: BundleSchemeHandler.url("Web/pictures.html" + (dark ? "?dark" : ""))))
    }

    /// Returns once the page asked for has loaded or could not (a call then fails, and its start is asked again).
    private func settled() async {
        guard !loaded else { return }
        await withCheckedContinuation { waiting.append($0) }
    }

    /// The load ended: the calls that waited go on.
    private func settle(loaded: Bool) {
        self.loaded = loaded
        waiting.forEach { $0.resume() }
        waiting = []
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        settle(loaded: true)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        settle(loaded: false)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        settle(loaded: false)
    }

    /// iPadOS ended the page's process: it is loaded again, as the score's spare page is (ScorePageSpare).
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        settle(loaded: false)
        webView.reload()
    }

    /// The page as the pictures call it (`ScorePage`): a call waits for the page to load. It holds the page weakly, so
    /// the pictures do not keep it.
    @MainActor
    private final class Port: ScorePage {
        weak var owner: PolkaPicturesPage?

        func run(_ command: PageCommand, _ argument: Any?) async throws -> Any? {
            guard let owner else { return nil }
            await owner.settled()
            return try await WebScorePage(owner.view).run(command, argument)
        }

        func post(_ command: PageCommand, _ argument: Any) {}
    }
}

/// The pictures' page standing in a screen, in its theme. It shows nothing and takes no touch (`view`).
struct PolkaPicturesPageView: UIViewRepresentable {
    let page: PolkaPicturesPage
    let dark: Bool

    func makeUIView(context: Context) -> WKWebView {
        page.view
    }

    func updateUIView(_ view: WKWebView, context: Context) {
        page.load(dark: dark)
    }
}
