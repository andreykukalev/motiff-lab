import SwiftUI
import WebKit

/// Bars of the piece engraved on their own for a small view of «Полка» (kit rules, «Знак своей фразы»; canvas F-04,
/// F-07, B-21; brief 4.3.18, 4.6.8): the start of a phrase in a row of «Фразы», a place beside another. music-core
/// writes the bars (`notation` with `bars`, the top staff alone with `staff`), Verovio lays them out, and the page
/// Web/excerpt.css and excerpt.js draw them in the kit's ink with a frame round the bars named (Scripts/score/excerpt.ts).
struct PolkaNotesExcerpt: Equatable, Sendable {
    /// How an excerpt is laid out.
    enum Layout: Equatable, Sendable {
        /// The start of a phrase: the top staff alone, small, as narrow as the music.
        case start
        /// A place beside another: every staff, across `width` points.
        case across(width: Double)
    }

    var svg: String
    /// The music's size in points, from the SVG's view box.
    var width: Double
    var height: Double

    /// Verovio's scales, in per cent of its own size: the notes of a row's start and of a place beside another.
    static let startScale = 26
    static let acrossScale = 40

    /// Verovio's options, as the Reference's music has them (`ReferenceEngraving.options`): one page as high as the
    /// music; a start as narrow as its bars, a place stretched across its width.
    static func options(_ layout: Layout) -> String {
        switch layout {
        case .start:
            return ReferenceEngraving.options(width: 0, stretch: false, scale: startScale)
        case .across(let width):
            return ReferenceEngraving.options(width: width, stretch: true, scale: acrossScale)
        }
    }

    /// What `notation` is asked: the bars, the top staff alone for a start, in the key shown; beside another place as written, whatever try stands there.
    static func request(bars: ClosedRange<Int>, layout: Layout, semitones: Int) -> String {
        var fields: [String: Any] = ["bars": ["first": bars.lowerBound, "last": bars.upperBound]]
        if layout == .start { fields["staff"] = "top" } else { fields["written"] = true }
        if semitones != 0 { fields["semitones"] = semitones }
        return facadeRequest(fields)
    }

    /// The bars of an open piece engraved; nil when music-core or Verovio cannot. Call it through `MusicCore.run`.
    static func engrave(piece: Int32, bars: ClosedRange<Int>, layout: Layout, semitones: Int) -> PolkaNotesExcerpt? {
        let answer = facadeObject(PieceCore(piece: piece).send(.notation, request(bars: bars, layout: layout, semitones: semitones)))
        guard let mei = answer?["mei"] as? String, !mei.isEmpty else { return nil }
        return engrave(mei: mei, layout: layout)
    }

    /// Notes music-core wrote, engraved; nil when Verovio cannot. Call it through `MusicCore.run`.
    static func engrave(mei: String, layout: Layout) -> PolkaNotesExcerpt? {
        let engraver = Engraver()
        engraver.setOptions(options(layout))
        guard engraver.load(mei), engraver.pageCount > 0 else { return nil }
        let svg = engraver.svg(page: 1)
        guard let size = ReferenceEngraving.viewBox(svg) else { return nil }
        return PolkaNotesExcerpt(svg: svg, width: size.width, height: size.height)
    }

    /// The page that shows the excerpt: the kit's tokens, the excerpt's stylesheet and module, and the bars to frame,
    /// counted from 0 in the excerpt's order.
    func page(framed: [Int]) -> String {
        """
        <!doctype html><html><head><meta charset="utf-8">\
        <meta name="viewport" content="width=device-width, initial-scale=1">\
        <link rel="stylesheet" href="polka-tokens.css"><link rel="stylesheet" href="excerpt.css">\
        <script type="module" src="excerpt.js"></script></head>\
        <body data-framed="\(framed.map(String.init).joined(separator: ","))">\(svg)</body></html>
        """
    }

    /// The height the excerpt takes shown `available` points wide.
    func height(at available: Double) -> Double {
        width > 0 ? available * height / width : 0
    }
}

/// An excerpt live: a web view of its own page, with nothing under the notes, that takes no touch and is hidden from
/// VoiceOver (the place it stands in says what it shows). Drawn again only when the excerpt or the framed bars
/// change. Only for the two places side by side: a list's rows show pictures (PolkaExcerptImages).
struct PolkaNotesExcerptView: UIViewRepresentable {
    let excerpt: PolkaNotesExcerpt
    var framed: [Int] = []

    func makeCoordinator() -> Shown { Shown() }

    func makeUIView(context: Context) -> WKWebView {
        Self.webView()
    }

    /// A web view for an excerpt's page: clear, still, taking no touch, hidden from VoiceOver.
    static func webView() -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.setURLSchemeHandler(BundleSchemeHandler(), forURLScheme: BundleSchemeHandler.scheme)
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.isOpaque = false
        view.backgroundColor = .clear
        view.scrollView.backgroundColor = .clear
        view.scrollView.isScrollEnabled = false
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        view.accessibilityElementsHidden = true
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {
        let page = excerpt.page(framed: framed)
        guard context.coordinator.page != page else { return }
        context.coordinator.page = page
        view.loadHTMLString(page, baseURL: BundleSchemeHandler.url("Web/"))
    }

    /// The page the view shows now.
    final class Shown {
        var page: String?
    }
}

/// The bars of an open piece engraved as the view comes, a place beside another across the width the view has. Until
/// it is engraved, and where it cannot be, its room is not taken.
struct PolkaEngravedBars: View {
    let piece: Int32
    let bars: ClosedRange<Int>
    var framed: [Int] = []
    let semitones: Int
    @State private var excerpt: PolkaNotesExcerpt?
    @State private var room: CGFloat = 0

    var body: some View {
        shown
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { room = $0 }
            .task(id: Asked(bars: bars, semitones: semitones, width: room)) { await engrave() }
    }

    @ViewBuilder private var shown: some View {
        if let excerpt, room > 0 {
            PolkaNotesExcerptView(excerpt: excerpt, framed: framed)
                .frame(width: room, height: excerpt.height(at: Double(room)))
                .polkaNotesCard()
        } else {
            Color.clear.frame(height: 0)
        }
    }

    private struct Asked: Equatable {
        let bars: ClosedRange<Int>
        let semitones: Int
        let width: CGFloat
    }

    private func engrave() async {
        guard room > 0 else { return }
        let piece = self.piece, bars = self.bars, semitones = self.semitones
        let layout = PolkaNotesExcerpt.Layout.across(width: Double(room))
        let engraved = await MusicCore.run { PolkaNotesExcerpt.engrave(piece: piece, bars: bars, layout: layout, semitones: semitones) }
        guard !Task.isCancelled else { return }
        excerpt = engraved
    }
}
