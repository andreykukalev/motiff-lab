import Combine

/// What of the piece the sheet shows now, for the frame of the piece's map (kit rules, «Карта пьесы»): the one owner of it, a view of
/// its own to observe, as it changes with every step of a scroll. The notes measure the piece in ticks, a PDF in pages (its first page
/// 0..<1). Written by what reads the sheet: the score's page (`DrawnPlaces`) or a PDF's pages (PolkaPdfSheetLead).
@MainActor
final class SheetInView: ObservableObject {
    struct Shown: Equatable {
        /// What the frame is over: it moves with the sheet, the gaps between the lines included.
        var stretch: Range<Double>
        /// What is read there: the lines of the notes at least half in view.
        var lines: Range<Double>
    }

    @Published private(set) var shown: Shown?

    /// Changes `shown`.
    func shows(_ now: Shown) {
        if now != shown { shown = now }
    }
}
