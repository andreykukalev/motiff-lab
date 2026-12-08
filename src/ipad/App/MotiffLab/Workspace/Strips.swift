import SwiftUI

/// The column of «Пюпитр» on every view of a piece (spec score-reading §3.1, v1.7 e-1, e-2): the top strip round the view's
/// bar, the room between the strips, the bottom shelf, laid out once for the notes, the PDF and the recording, so
/// switching views moves nothing in either strip (VIEW-04). The strips lie over whatever the room holds, so nothing from
/// it ever lies on them; the read-only line hangs under the top strip (`ReadOnlyLine`). The keyboard never changes the
/// screen's size (#582 item 16): before, a chat's keyboard shrank it, portrait read as landscape and the sheets, the
/// drawer, the strips and the page's room moved, and back again as it went; a chat keeps itself clear of the keyboard
/// (AskFlow, KeyboardRoom). In concert mode (spec score-reading §5, v1.7 e-7) the column is `bare`: no strips, the room the
/// whole window, the iPad's status bar hidden and its home indicator out of the way. The notes are not laid out again for
/// the larger room: «Ноты крупнее» keeps the page of «Пюпитр» (ScreenPage, the lead's decision 29, E-concert-5). While a
/// popover is open (`stripPopover`) the room is shielded: a touch there only closes it (`PopoverShield`, E-popover-1).
struct Strips<Top: View, Room: View, Shelf: View>: View {
    /// Concert mode: only the room.
    var bare = false
    /// The top strip's content, handed the bar's width (the screen's less the strip's margins, TopBar) and whether the
    /// screen is landscape («Вид страницы» offers its sizes by it).
    @ViewBuilder let top: (_ barWidth: CGFloat, _ landscape: Bool) -> Top
    /// What the room between the strips holds, handed its size and whether the screen is landscape.
    @ViewBuilder let room: (_ size: CGSize, _ landscape: Bool) -> Room
    /// The bottom shelf's content.
    @ViewBuilder let shelf: () -> Shelf
    /// The popovers open from the strips or the room (`OpenPopoversKey`), which the room's shield closes.
    @State private var popovers = OpenPopovers()

    var body: some View {
        GeometryReader { screen in
            let landscape = screen.size.width > screen.size.height
            VStack(spacing: 0) {
                if !bare {
                    top(screen.size.width - 2 * DockedStrip.margin, landscape)
                        .modifier(DockedStrip(edge: .top))
                        .overlay(alignment: .bottomLeading) { ReadOnlyLine().padding(.leading, DockedStrip.margin) }
                        .zIndex(1)
                }
                GeometryReader { space in
                    room(space.size, landscape)
                        // E-popover-1: a touch on the notes, the pages, the roll or a sheet beside an open popover only
                        // closes it; the strips are not shielded, so another item of a bar acts, as on iPadOS's bars.
                        .overlay { PopoverShield(popovers: popovers) }
                }
                // Where the page lies, for the picture «Продолжить» keeps of it (spec library-on-call §3).
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { PieceRoom.frame = $0 }
                // Above a hidden keyboard's bar (iPadOS's «RU» and Undo), never above the keyboard itself (v0.6.4,
                // E-score-5), which the screen ignores.
                if !bare {
                    shelf()
                        .modifier(DockedStrip(edge: .bottom))
                        .keyboardLift(barOnly: true)
                        .zIndex(1)
                }
            }
            .onPreferenceChange(OpenPopoversKey.self) { popovers = $0 }
        }
        .ignoresSafeArea(.keyboard)
        .statusBarHidden(bare)
        .persistentSystemOverlays(bare ? .hidden : .automatic)
    }
}

extension View {
    /// Where what the player opened under the top strip hangs over the page (E-score-3): the strip's margin at the sides,
    /// a gap below it; the same on every view.
    func hungUnderTopStrip() -> some View {
        padding(.horizontal, DockedStrip.margin).padding(.top, CGFloat.ds("s-2"))
    }
}

/// The piece's one line that it opened read-only (project file 18, `PieceScreen`), hung under the top strip of every view
/// of the piece without changing its height or taking a touch; nothing for a piece that saves.
private struct ReadOnlyLine: View {
    @Environment(\.readOnlyLine) private var readOnlyLine

    var body: some View {
        if let readOnlyLine {
            Text(readOnlyLine).dsType(.caption).foregroundStyle(Color.ds("warning"))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CGFloat.ds("s-3"))
                .padding(.vertical, CGFloat.ds("s-1"))
                .background(Color.ds("surface"), in: RoundedRectangle(cornerRadius: CGFloat.ds("r-s")))
                .alignmentGuide(.bottom) { $0[.top] - CGFloat.ds("s-2") }
                .allowsHitTesting(false)
        }
    }
}

private struct ReadOnlyLineKey: EnvironmentKey {
    static let defaultValue: String? = nil
}

extension EnvironmentValues {
    /// The line that the piece shown opened read-only, for a project a newer version saved (`PieceSummary.readOnly`); nil
    /// for a piece that saves. Written once, by `PieceScreen`, for every view of the piece.
    var readOnlyLine: String? {
        get { self[ReadOnlyLineKey.self] }
        set { self[ReadOnlyLineKey.self] = newValue }
    }
}
