import CoreGraphics

/// The room a PDF's pages are fitted to: what a panel open under them takes of it, and the size a page has in the whole
/// room, which it keeps over the panel (canvas PD-13).
struct PdfRoom {
    /// How much of the room's height the panel takes; what does not show is scrolled to.
    var below: CGFloat = 0
    /// PDFKit's own zoom for a page whole in a room, the last taken with nothing under the pages.
    private var whole: (page: CGSize, room: CGSize, zoom: CGFloat)?

    /// Keeps the `zoom` at which PDFKit shows `page` whole in `room`; nothing over a panel, whose room is not the whole one.
    mutating func keep(_ zoom: CGFloat, page: CGSize, in room: CGSize) {
        if below == 0 { whole = (page, room, zoom) }
    }

    /// The zoom kept for such a page in such a room; nil for another, which was not measured.
    func kept(page: CGSize, in room: CGSize) -> CGFloat? {
        // A panel's height is told apart from the pages' own, a rounding away from it.
        guard let whole, whole.page == page, abs(whole.room.width - room.width) < 1, abs(whole.room.height - room.height) < 1 else { return nil }
        return whole.zoom
    }
}
