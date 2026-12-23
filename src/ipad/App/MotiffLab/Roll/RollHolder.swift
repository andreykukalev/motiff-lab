import SwiftUI
import WebKit

/// The roll's one web view in the screen. Each time the lanes are shown their holder takes the web view, which fills it at
/// every layout, so it has the room's size whenever the iPad turns (#338). A holder that is going never takes it back
/// (#495 BUG-01).
struct ScoreRollView: UIViewRepresentable {
    let roll: RollController

    func makeUIView(context: Context) -> RollHolder {
        RollHolder(roll.webView)
    }

    func updateUIView(_ holder: RollHolder, context: Context) {}

    /// All the room it is offered, never the size the web view kept from its last place.
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: RollHolder, context: Context) -> CGSize? {
        guard let width = proposal.width, let height = proposal.height, width.isFinite, height.isFinite else { return nil }
        return CGSize(width: width, height: height)
    }
}

/// The view the roll's web view fills, from when it is made until a newer one takes it.
final class RollHolder: UIView {
    private let webView: WKWebView

    init(_ webView: WKWebView) {
        self.webView = webView
        super.init(frame: .zero)
        addSubview(webView)
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if webView.superview === self {
            webView.frame = bounds
        }
    }
}
