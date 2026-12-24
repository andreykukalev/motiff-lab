import CoreGraphics

/// The room a PDF's pages are fitted to: what a panel open under them takes of it, and the size a page has in the whole
/// room, which it keeps over the panel (canvas PD-13).
struct PdfRoom {
    /// How much of the room's height the panel takes; what does not show is scrolled to.
    var below: CGFloat = 0
    /// PDFKit's own zoom for a page whole in a room, as taken with nothing under the pages, the last rooms': with the panels
    /// there and away, and as the iPad was held before.
    private var whole: [(page: CGSize, room: CGSize, zoom: CGFloat)] = []
    private static let rooms = 4

    /// Keeps the `zoom` at which PDFKit shows `page` whole in `room`; nothing over a panel, whose room is not the whole one.
    mutating func keep(_ zoom: CGFloat, page: CGSize, in room: CGSize) {
        guard below == 0 else { return }
        whole.removeAll { $0.page == page && $0.room == room }
        whole.append((page: page, room: room, zoom: zoom))
        if whole.count > Self.rooms { whole.removeFirst() }
    }

    /// The zoom kept for such a page in such a room; nil for another, which was not measured.
    func kept(page: CGSize, in room: CGSize) -> CGFloat? {
        // A panel's height is told apart from the pages' own, a rounding away from it.
        whole.last { $0.page == page && abs($0.room.width - room.width) < 1 && abs($0.room.height - room.height) < 1 }?.zoom
    }
}
