import WebKit

/// Loads a web view's page again when iPadOS ends its WebContent process (core and iPad review v0.6.5, finding 5): under
/// memory pressure, with a large score's SVG beside a PDF, the process may go; the view then stays blank and every call
/// into it fails quietly. The page loads again, says it is ready, and its controller draws it again from what it holds.
/// The web view keeps its navigation delegate weakly, so the controller keeps this. The load's steps are the switch's
/// phases (ProbeCounts, the switch test): `nav` as WebKit starts it, `commit` once the page's process is up and has the
/// page, `loaded` once its modules ran, `failed`, and `lost` as the process ends, each after `phase` ("" for the score's
/// page, "roll" for the roll's).
final class WebContentWatch: NSObject, WKNavigationDelegate {
    private let phase: String
    private let ended: @MainActor () -> Bool
    /// The controller emptied the page and loads it again as it is wanted: until then nothing else does.
    @MainActor var rests = false

    /// `ended`: the process is gone; whether the page is to be loaded again now, or by its controller later.
    init(phase: String, ended: @escaping @MainActor () -> Bool) {
        self.phase = phase
        self.ended = ended
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        ProbeCounts.shared.mark(phase + "nav")
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        ProbeCounts.shared.mark(phase + "commit")
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        ProbeCounts.shared.mark(phase + "loaded")
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) {
        ProbeCounts.shared.mark(phase + "failed")
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
        ProbeCounts.shared.mark(phase + "failed")
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        ProbeCounts.shared.mark(phase + "lost")
        MainActor.assumeIsolated {
            if ended(), !rests { webView.reload() }
        }
    }
}
