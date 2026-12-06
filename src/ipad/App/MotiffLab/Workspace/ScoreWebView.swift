import SwiftUI
import WebKit

/// The score's page: the controller's one web view (ScoreController, Web/score.html), under everything over the score.
struct ScoreWebView: UIViewRepresentable {
    @ObservedObject var score: ScoreController
    let piece: OpenPiece
    let dark: Bool

    /// The score page made ahead for the next notes (`SparePage`); nil while none waits.
    @MainActor private static var spare: SparePage?

    /// A score page made ahead, so the next notes do not wait for WebKit's process and the page's modules (0019; about
    /// 2.5 s for each new web view, run 47577473137): at launch, and again each time a score has landed (`ScoreController`),
    /// off its way. One waits at most, as the blank web view made at launch did before (v1.12 switch-speed, E-switch-7).
    @MainActor static func prewarm() {
        guard spare == nil else { return }
        spare = SparePage()
    }

    /// The page made ahead, loaded or loading, which the score taking it owns from now on; a new one when none waits.
    @MainActor static func takePage() -> SparePage {
        let page = spare ?? SparePage()
        spare = nil
        return page
    }

    /// The page made ahead lost its process before a score took it: it goes, and the next score makes its own.
    @MainActor fileprivate static func drop(_ page: SparePage) {
        if spare === page { spare = nil }
    }

    func makeUIView(context: Context) -> WKWebView {
        score.webView
    }

    func updateUIView(_ view: WKWebView, context: Context) {
        // Out of SwiftUI's update (#675): showing a new piece opens the selection's, the sources' and the focus's models,
        // whose published values may not change while SwiftUI updates the view; the next turn of the main queue shows it,
        // unless the screen has gone by then.
        let score = self.score, piece = self.piece, dark = self.dark
        DispatchQueue.main.async { [weak score] in score?.show(piece, dark: dark) }
        // The stylus menu opens where the Pencil is over any part of the screen, the roll's too (#521 7).
        score.watchStylus(in: view.window)
    }
}

/// A score page loading Web/score.html in its own web view before any score asks for it (`ScoreWebView.prewarm`): the page's
/// messages go through `relay`, which keeps its "ready" for the score that takes it later. Holds nothing of a piece.
@MainActor
final class SparePage {
    let view: TurningWebView
    let relay = PageRelay()
    /// Drops the page if its process ends while it waits; the score that takes it watches it with its own.
    private var watch: WebContentWatch?

    init() {
        let configuration = WKWebViewConfiguration()
        configuration.setURLSchemeHandler(BundleSchemeHandler(), forURLScheme: BundleSchemeHandler.scheme)
        view = TurningWebView(frame: .zero, configuration: configuration)
        view.configuration.userContentController.add(relay, name: "score")
        let watch = WebContentWatch { [weak self] in
            guard let self else { return }
            self.relay.ready = false
            ScoreWebView.drop(self)
        }
        self.watch = watch
        view.navigationDelegate = watch
        view.load(URLRequest(url: BundleSchemeHandler.url("Web/score.html")))
    }
}

/// Passes the page's messages to the score that took it, without the web view keeping the controller alive; a "ready"
/// that came before any took it is kept and told as one does (`attach`).
final class PageRelay: NSObject, WKScriptMessageHandler {
    weak var controller: ScoreController?
    /// The page said it was ready (`window.motiff` there), and has not lost its process since.
    var ready = false

    /// The score takes the page's messages from now on, the "ready" said already too.
    @MainActor func attach(_ controller: ScoreController) {
        self.controller = controller
        if ready { controller.pageDidLoad() }
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if message.body as? String == "ready" {
            ready = true
            MainActor.assumeIsolated { controller?.pageDidLoad() }
        } else if let body = message.body as? [String: Any] {
            MainActor.assumeIsolated { controller?.received(body) }
        }
    }
}
