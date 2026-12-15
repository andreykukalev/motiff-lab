import SwiftUI
import WebKit

/// The notation on the paper of the score, engraved again when the music or the width changes; read out by its label.
struct ReferenceNotation: View {
    let mei: String
    var stretch = false
    let label: String
    @State private var width: Double = 0
    @State private var engraving: ReferenceEngraving?

    var body: some View {
        ReferenceNotationPage(engraving: engraving, stretch: stretch)
            .frame(height: max(CGFloat.ds("s-8"), engraving.map { CGFloat($0.height(at: width, stretch: stretch)) } ?? CGFloat.ds("s-8")))
            .frame(maxWidth: .infinity)
            .padding(CGFloat.ds("s-3"))
            .background(Color.ds("paper"), in: RoundedRectangle(cornerRadius: CGFloat.ds("r-m")))
            .overlay(RoundedRectangle(cornerRadius: CGFloat.ds("r-m")).strokeBorder(Color.ds("hairline")))
            .background(GeometryReader { box in
                Color.clear
                    .onAppear { width = Double(box.size.width) - 2 * Double(CGFloat.ds("s-3")) }
                    .onChange(of: box.size.width) { _, next in width = Double(next) - 2 * Double(CGFloat.ds("s-3")) }
            })
            .task(id: "\(mei.hashValue).\(Int(width))") {
                let mei = self.mei, width = self.width, stretch = self.stretch
                engraving = await MusicCore.run { ReferenceEngraving.engrave(mei, width: width, stretch: stretch) }
            }
            .accessibilityElement()
            .accessibilityAddTraits(.isImage)
            .accessibilityLabel(label)
    }
}

/// The engraved SVG in a small web view, the notation in the paper's ink.
private struct ReferenceNotationPage: UIViewRepresentable {
    let engraving: ReferenceEngraving?
    let stretch: Bool

    /// The page last loaded, so an update that changes nothing does not load it again.
    final class Shown {
        var page = ""
    }

    func makeCoordinator() -> Shown { Shown() }

    func makeUIView(context: Context) -> WKWebView {
        let view = WKWebView()
        view.isOpaque = false
        view.scrollView.isScrollEnabled = false
        ([view, view.scrollView] as [UIView]).forEach { $0.backgroundColor = .clear }
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {
        let page = html
        if context.coordinator.page != page {
            context.coordinator.page = page
            view.loadHTMLString(page, baseURL: nil)
        }
    }

    private var html: String {
        let tokens = DesignTokens.stands.light
        let paper = tokens["paper"] ?? ""
        let ink = tokens["notation"] ?? ""
        let width = stretch ? "100%" : "min(100%, \(Int((engraving?.width ?? 0).rounded()))px)"
        return """
        <!doctype html><html><head><meta name="viewport" content="width=device-width, initial-scale=1">
        <style>
        html, body { margin: 0; background: \(paper); color: \(ink); }
        body > svg { display: block; width: \(width); height: auto; margin: 0 auto; fill: \(ink); color: \(ink); }
        svg [color] { color: \(ink) !important; }
        </style></head><body>
        \(engraving?.svg ?? "")
        </body></html>
        """
    }
}
