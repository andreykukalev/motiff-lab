import SwiftUI

/// The bar over the score and over a PDF alike (#479 item 13; 0.6.1 #582 item 2): the same start in both views (Back and
/// the title, which opens the Contents, then the switch of views), then the pages in view, then each view's own actions at
/// the right. The start never gives way: the title shows whole up to a share of the bar (BarFit), on the same width in both
/// views, so switching views moves nothing there. What gives way where the bar is short is the rest, in this order: the
/// view's note goes (whole, v1.4), then the pages in view (whole, never cut to an ellipsis), then the actions take their
/// compact form, then they scroll sideways. Before 0.6.1 the score's longer row of actions squeezed the title to nothing
/// and cut the pages to a lone «…». Since v1.7 («Пюпитр», e-1, e-2) it is the top strip's row on every view, on the strip's
/// surface (`Strips`), no capsule of its own. Since v1.11 («Спокойный экран», plan item 1) every target in it takes a
/// whole fingertip (`itemReach` = `h-touch`, as the bottom shelf's), its tint as large as ever (`h-control`, ds.css
/// `.bar .act`).
struct TopBar<Leading: View, Actions: View, Compact: View>: View {
    /// The bar's width: the screen's, less the strip's margins (`DockedStrip.margin`).
    let width: CGFloat
    /// "p. 2 of 4", or nil before the pages are laid out.
    let pages: String?
    /// The view's note after the start («По записи источника, 4 такта записаны приложением»); nil for none.
    var note: String? = nil
    @ViewBuilder let leading: () -> Leading
    @ViewBuilder let actions: () -> Actions
    @ViewBuilder let compact: () -> Compact

    var body: some View {
        HStack(spacing: CGFloat.ds("s-2")) {
            HStack(spacing: CGFloat.ds("s-2")) { leading() }
                .environment(\.barTitleCap, BarFit.titleCap(barWidth: width))
                .fixedSize()
            ViewThatFits(in: .horizontal) {
                rest(note: note, pages: pages) { actions() }
                rest(note: note, pages: nil) { actions() }
                rest(pages: pages) { actions() }
                rest(pages: nil) { actions() }
                rest(pages: nil) { compact() }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CGFloat.ds("s-2")) { compact() }
                }
                .defaultScrollAnchor(.trailing)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, CGFloat.ds("s-2"))
        // A fingertip high, and higher with a larger Dynamic Type, so a word never runs out of the strip (E-bar-6).
        .frame(minHeight: CGFloat.ds("h-touch"))
        .environment(\.itemReach, CGFloat.ds("h-touch"))  // E-bar-10
    }

    private func rest(note: String? = nil, pages: String?, @ViewBuilder _ actions: () -> some View) -> some View {
        HStack(spacing: CGFloat.ds("s-2")) {
            if let note { Tag(text: note, kind: .assumed).lineLimit(1).fixedSize() }
            if let pages { BarPages(text: pages) }
            Spacer(minLength: CGFloat.ds("s-2"))
            actions()
        }
    }
}

/// The room the bar gives its start (#582 item 2), from the bar's width alone, so the score and the PDF lay it out alike.
enum BarFit {
    /// The share of the bar the piece's title may take at most; a longer title ends in an ellipsis there.
    static let titleShare: CGFloat = 0.25

    /// The widest the title shows on a bar this wide; unbounded before the bar has a width.
    static func titleCap(barWidth: CGFloat) -> CGFloat {
        barWidth > 0 ? (barWidth * titleShare).rounded(.down) : .infinity
    }
}

private struct BarTitleCapKey: EnvironmentKey {
    static let defaultValue: CGFloat = .infinity
}

extension EnvironmentValues {
    /// The widest the piece's title shows in the bar (BarFit).
    var barTitleCap: CGFloat {
        get { self[BarTitleCapKey.self] }
        set { self[BarTitleCapKey.self] = newValue }
    }
}

/// Lays its one view out at most `cap` wide, at its own width when narrower: a title asked for its ideal width ends in an
/// ellipsis at the cap instead of running on (`frame(maxWidth:)` would widen a short title to the cap).
struct WidthCap: Layout {
    let cap: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let view = subviews.first else { return .zero }
        return view.sizeThatFits(ProposedViewSize(width: min(proposal.width ?? .infinity, cap), height: proposal.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: bounds.height))
    }
}

/// The start of the bar on the score, the PDF and the recording alike (#479 item 13): «Библиотека» and the title, which
/// opens the Contents the way a reader opens a book at its contents and always shows (#582 item 2; since v1.11 the one
/// way to the Contents in the bar, its icon gone: kit 01-ux-concept «The Contents drawer»). On the piece
/// the library opened, «Библиотека» opens the library's panel over the notes (spec library-on-call §2, `openLibrary`); on a
/// view shown over the piece (other notes, a PDF linked in Files) Back closes that view, as before.
struct BarLeading: View {
    let title: String
    @Binding var contentsOpen: Bool
    let text: UIText
    let back: () -> Void
    @Environment(\.barTitleCap) private var titleCap
    @Environment(\.openLibrary) private var openLibrary

    var body: some View {
        HStack(spacing: CGFloat.ds("s-2")) {
            if let openLibrary {
                Button(action: openLibrary) {
                    Text(text["nav.library"])
                        .dsType(.label)
                        .fontWeight(.semibold)
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.horizontal, CGFloat.ds("s-2"))
                        .frame(minHeight: CGFloat.ds("h-control"))
                }
                .buttonStyle(BarActionStyle())
                .accessibilityHint(text["nav.libraryHint"])
            } else {
                Button(action: back) {
                    BarIcon(name: "back")
                }
                .buttonStyle(BarActionStyle())
                .accessibilityLabel(text["nav.back"])
            }
            Button {
                contentsOpen.toggle()
            } label: {
                WidthCap(cap: titleCap) {
                    Text(title).barTitle(on: contentsOpen)
                }
                .padding(.horizontal, CGFloat.ds("s-2"))
                .frame(minHeight: CGFloat.ds("h-control"))
            }
            .buttonStyle(BarActionStyle(on: contentsOpen))
            .accessibilityLabel(text.format("contents.open", title))
            .accessibilityAddTraits(contentsOpen ? [.isHeader, .isSelected] : .isHeader)
        }
    }
}

private struct OpenLibraryKey: EnvironmentKey {
    static var defaultValue: (() -> Void)? { nil }
}

extension EnvironmentValues {
    /// Opens the library's panel over the piece (spec library-on-call §2): given by the library to the piece it opened, nil on
    /// a view shown over the piece, whose bar keeps Back.
    var openLibrary: (() -> Void)? {
        get { self[OpenLibraryKey.self] }
        set { self[OpenLibraryKey.self] = newValue }
    }
}

/// The pages in view, after the switch in the bar: shown whole or not at all, the first to give way where the bar is short
/// of room (#479 item 13, #582 item 2).
struct BarPages: View {
    let text: String

    var body: some View {
        Text(text)
            .dsType(.label)
            .foregroundStyle(Color.ds("ink-2"))
            .lineLimit(1)
            .fixedSize()
            .padding(.leading, CGFloat.ds("s-2"))
    }
}

/// An action's icon in the bar (ds.css `.bar .act`): the kit's 24 pt icon on its `h-control` square, the tint's size; the
/// touch round it is the bar's fingertip (`itemReach`).
struct BarIcon: View {
    let name: String

    var body: some View {
        Icon(name: name, size: CGFloat.ds("icon-l")).frame(width: CGFloat.ds("h-control"), height: CGFloat.ds("h-control"))
    }
}

/// More at the bar's end, on the notes, the PDF and the recording alike (VIEW-04): the kit's `more`, tinted while its
/// popover is open, and the popover under it.
struct BarMoreButton<Content: View>: View {
    @Binding var open: Bool
    let text: UIText
    @ViewBuilder let content: () -> Content

    var body: some View {
        Button {
            open.toggle()
        } label: {
            BarIcon(name: "more")
        }
        .buttonStyle(BarActionStyle(on: open))
        .accessibilityLabel(text["bar.more"])
        .stripPopover(isPresented: $open, content: content)
    }
}

/// A bar menu's content in its popover («Вид», «Инструмент»): the popover's width, as tall as what it holds, and scrolling
/// only where the screen is shorter than that (a larger Dynamic Type, an iPad mini on its side); a popover in Split View too.
struct BarMenuScroll<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        ViewThatFits(in: .vertical) {
            content()
            ScrollView { content() }
        }
        .frame(width: ScoreScreen.popoverWidth, alignment: .leading)
        .presentationCompactAdaptation(.popover)
    }
}
