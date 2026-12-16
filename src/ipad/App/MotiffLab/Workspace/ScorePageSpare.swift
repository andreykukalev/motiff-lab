import WebKit

/// The score's page made and loaded before a piece opens (docs/performance.md, a piece open within 1 s): a web view
/// made as the piece opens took about 2.3 s on the simulator from being made to WebKit starting its page (speed run
/// 49668466446, the probe's `webview` to `nav`), so the next `ScoreController` takes one already loaded and only draws.
/// One spare at a time, made while nothing opens: as the library shows and after a piece's pages land.
@MainActor
enum ScorePageSpare {
    private static var spare: Spare?

    /// A web view for the score's page, which reads the app's own files (`BundleSchemeHandler`).
    static func make() -> TurningWebView {
        let configuration = WKWebViewConfiguration()
        configuration.setURLSchemeHandler(BundleSchemeHandler(), forURLScheme: BundleSchemeHandler.scheme)
        return TurningWebView(frame: .zero, configuration: configuration)
    }

    /// Makes the spare and starts loading its page, unless there is one.
    static func prepare() {
        guard spare == nil else { return }
        spare = Spare(make())
    }

    /// `prepare` in a second, once what the screen draws now is drawn: the library's first frame, a piece's marks; a
    /// timer on the main queue.
    static func prepareAfterDrawing() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { prepare() }
    }

    /// The spare, its page loading or ready, for the controller being made, which hears the page's messages from now on;
    /// nil when there is none. It is no longer the spare.
    static func take() -> Spare? {
        defer { spare = nil }
        spare?.handOver()
        return spare
    }

    /// A spare web view, which hears its page say «ready» until a controller takes it, and loads it again if iPadOS ends
    /// its process meanwhile (as `WebContentWatch` does for a controller's).
    final class Spare: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        let webView: TurningWebView
        private(set) var ready = false

        @MainActor init(_ webView: TurningWebView) {
            self.webView = webView
            super.init()
            webView.configuration.userContentController.add(self, name: "score")
            webView.navigationDelegate = self
            webView.load(URLRequest(url: BundleSchemeHandler.url("Web/score.html")))
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            if message.body as? String == "ready" { ready = true }
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            ready = false
            webView.reload()
        }

        /// The page's messages go to the controller that took it: this hears none from now on (and no longer keeps
        /// itself alive through the web view).
        @MainActor fileprivate func handOver() {
            webView.configuration.userContentController.removeScriptMessageHandler(forName: "score")
        }
    }
}
