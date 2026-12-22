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

    /// What `notation` is asked: the bars, the top staff alone for a start, in the key shown.
    static func request(bars: ClosedRange<Int>, layout: Layout, semitones: Int) -> String {
        var fields: [String: Any] = ["bars": ["first": bars.lowerBound, "last": bars.upperBound]]
        if layout == .start { fields["staff"] = "top" }
        if semitones != 0 { fields["semitones"] = semitones }
        return facadeRequest(fields)
    }

    /// The bars of an open piece engraved; nil when music-core or Verovio cannot. Call it through `MusicCore.run`.
    static func engrave(piece: Int32, bars: ClosedRange<Int>, layout: Layout, semitones: Int) -> PolkaNotesExcerpt? {
        let answer = facadeObject(PieceCore(piece: piece).send(.notation, request(bars: bars, layout: layout, semitones: semitones)))
        guard let mei = answer?["mei"] as? String, !mei.isEmpty else { return nil }
        let engraver = Engraver()
        engraver.setOptions(options(layout))
        guard engraver.load(mei), engraver.pageCount > 0 else { return nil }
        let svg = engraver.svg(page: 1)
        guard let size = ReferenceEngraving.viewBox(svg) else { return nil }
        return PolkaNotesExcerpt(svg: svg, width: size.width, height: size.height)
    }

    /// The page that shows the excerpt: the kit's tokens (the dark theme's with `dark`), the excerpt's stylesheet and
    /// module, and the bars to frame, counted from 0 in the excerpt's order.
    func page(framed: [Int], dark: Bool) -> String {
        """
        <!doctype html><html\(dark ? " data-polka-theme=\"dark\"" : "")><head><meta charset="utf-8">\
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

/// An excerpt as a picture: a web view of its own page, with nothing under the notes, that takes no touch and is
/// hidden from VoiceOver (the row or the place it stands in says what it shows). Drawn again only when the excerpt,
/// the framed bars or the theme change.
struct PolkaNotesExcerptView: UIViewRepresentable {
    let excerpt: PolkaNotesExcerpt
    var framed: [Int] = []
    let dark: Bool

    func makeCoordinator() -> Shown { Shown() }

    func makeUIView(context: Context) -> WKWebView {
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
        let page = excerpt.page(framed: framed, dark: dark)
        guard context.coordinator.page != page else { return }
        context.coordinator.page = page
        view.loadHTMLString(page, baseURL: BundleSchemeHandler.url("Web/"))
    }

    /// The page the view shows now.
    final class Shown {
        var page: String?
    }
}

/// The bars of an open piece engraved as the view comes, and shown at the size its layout gives: a row's start at its
/// own size, cut at `PolkaMeasure.phraseRowNotes`; a place across the width the view has. Until it is engraved, and
/// where it cannot be, its room stays empty (a start's) or is not taken (a place's).
struct PolkaEngravedBars: View {
    let piece: Int32
    let bars: ClosedRange<Int>
    /// True for a row's start, false for a place across the view's width.
    let start: Bool
    var framed: [Int] = []
    let semitones: Int
    let dark: Bool
    @State private var excerpt: PolkaNotesExcerpt?
    @State private var room: CGFloat = 0

    var body: some View {
        Group {
            if start {
                shown(width: excerpt?.width).frame(width: PolkaMeasure.phraseRowNotes, alignment: .leading).clipped()
            } else {
                shown(width: excerpt == nil ? nil : Double(room)).frame(maxWidth: .infinity, alignment: .leading)
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { room = $0 }
            }
        }
        .task(id: Asked(bars: bars, semitones: semitones, width: start ? 0 : room)) { await engrave() }
    }

    @ViewBuilder private func shown(width: Double?) -> some View {
        if let excerpt, let width, width > 0 {
            PolkaNotesExcerptView(excerpt: excerpt, framed: framed, dark: dark)
                .frame(width: width, height: excerpt.height(at: width))
        } else {
            Color.clear.frame(height: start ? PolkaSize.touchMin : 0)
        }
    }

    private struct Asked: Equatable {
        let bars: ClosedRange<Int>
        let semitones: Int
        let width: CGFloat
    }

    private func engrave() async {
        guard start || room > 0 else { return }
        let piece = self.piece, bars = self.bars, semitones = self.semitones
        let layout: PolkaNotesExcerpt.Layout = start ? .start : .across(width: Double(room))
        let engraved = await MusicCore.run { PolkaNotesExcerpt.engrave(piece: piece, bars: bars, layout: layout, semitones: semitones) }
        guard !Task.isCancelled else { return }
        excerpt = engraved
    }
}
