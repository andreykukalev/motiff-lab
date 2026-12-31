import SwiftUI
import WebKit

/// The web view of a sheet of rows of notes: the page `name`.html of the app, which says "ready" once its script runs, the first time and
/// each time it loads anew after iPadOS ended its process, and posts what the musician does to the handler of the same name.
@MainActor
final class PolkaSheetPage: NSObject {
    let webView: WKWebView
    /// The page can be told what it shows.
    var loaded: () -> Void = {}
    /// Its process ended: it loads again and says so.
    var lost: () -> Void = {}
    var said: ([String: Any]) -> Void = { _ in }
    private var watch: WebContentWatch?

    init(_ name: String) {
        let configuration = WKWebViewConfiguration()
        configuration.setURLSchemeHandler(BundleSchemeHandler(), forURLScheme: BundleSchemeHandler.scheme)
        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()
        configuration.userContentController.add(PolkaSheetRelay(self), name: name)
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.bounces = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        let watch = WebContentWatch(phase: name) { [weak self] in
            self?.lost()
            return true
        }
        self.watch = watch
        webView.navigationDelegate = watch
        webView.load(URLRequest(url: BundleSchemeHandler.url("Web/\(name).html")))
    }
}

/// Passes the page's messages on without the web view keeping the sheet alive.
private final class PolkaSheetRelay: NSObject, WKScriptMessageHandler {
    weak var page: PolkaSheetPage?

    init(_ page: PolkaSheetPage) {
        self.page = page
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if message.body as? String == "ready" {
            MainActor.assumeIsolated { page?.loaded() }
        } else if let body = message.body as? [String: Any] {
            MainActor.assumeIsolated { page?.said(body) }
        }
    }
}

/// A sheet's web view on the screen.
struct PolkaSheetView: UIViewRepresentable {
    let webView: WKWebView

    func makeUIView(context: Context) -> WKWebView { webView }

    func updateUIView(_ view: WKWebView, context: Context) {}
}
