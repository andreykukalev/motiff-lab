import SwiftUI
import WebKit

/// The page that draws starts of places in notes as pictures where no score is on the screen (the library's list of a
/// label's places): a small web view of `Web/pictures.html`, which offers the score page's `excerptPicture` alone
/// (Scripts/score/ipad-page/page-pictures.ts) in the theme it was loaded in, and the pictures it draws (`images`). It
/// stands in the screen that lists the places (`PolkaPicturesPageView`), showing nothing. On a piece's own screen the
/// score's page draws instead (`PolkaPieceSession.excerpts`). The page says «ready» once its script offers the
/// function, as the score's page does (`pictures.js`; message handler `pictures`), and a call waits for that, never
/// for WebKit's end of the navigation: a call made then got no picture, the module had not run (#1076 and #1077, iPad
/// runs of 22 December: red on 0518512c, green on 8dc9bd4b with only the wait changed). Not for anything else of the
/// score page.
@MainActor
final class PolkaPicturesPage: NSObject, ObservableObject, WKNavigationDelegate {
    let view = PolkaNotesExcerptView.webView()
    /// The starts this page draws, each made once while it stands.
    let images: PolkaExcerptImages
    /// The theme the page was last loaded in; nil before the first.
    private var dark: Bool?
    private(set) var loaded = false
    /// The calls that wait for the page to say «ready».
    private var waiting: [CheckedContinuation<Void, Never>] = []

    /// `images` makes the pictures over the page given; the tests give their own engraving.
    init(images: @MainActor (ScorePage) -> PolkaExcerptImages = { PolkaExcerptImages(page: $0) }) {
        let port = Port()
        self.images = images(port)
        super.init()
        port.owner = self
        view.configuration.userContentController.add(port, name: "pictures")
        view.navigationDelegate = self
    }

    /// Loads the page in the theme, unless it stands in it. Calls made meanwhile wait for it.
    func load(dark: Bool) {
        guard self.dark != dark else { return }
        self.dark = dark
        loaded = false
        view.load(URLRequest(url: BundleSchemeHandler.url("Web/pictures.html" + (dark ? "?dark" : ""))))
    }

    /// Returns once the page asked for has said «ready» or could not load (a call then fails, and its start is asked
    /// again).
    private func settled() async {
        guard !loaded else { return }
        await withCheckedContinuation { waiting.append($0) }
    }

    /// The page is ready, or its load failed: the calls that waited go on.
    fileprivate func settle(loaded: Bool) {
        self.loaded = loaded
        waiting.forEach { $0.resume() }
        waiting = []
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

    /// The page as the pictures call it (`ScorePage`), and who hears it say «ready»: a call waits for that. It holds
    /// the page weakly, so neither the pictures nor the web view keep it.
    @MainActor
    private final class Port: NSObject, ScorePage, WKScriptMessageHandler {
        weak var owner: PolkaPicturesPage?

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            if message.body as? String == "ready" { owner?.settle(loaded: true) }
        }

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
