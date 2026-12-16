@testable import MotiffLab

/// The score as Check sees it (`CheckScore`), for `CheckModelTests` and `ReadingMarksTests`: what was asked of it, in
/// order, and the passages and bars it was asked to select.
@MainActor
final class FakeCheckScore: CheckScore {
    var pieceId: Int32?
    /// Why the roll's notes cannot be edited now (another key); nil where they can.
    var noteEditRefusal: String?
    private(set) var asked: [String] = []
    private(set) var shown: [Range<Double>] = []
    private(set) var selected: [ClosedRange<Int>] = []

    func showSpan(_ span: Range<Double>) {
        shown.append(span)
    }

    func selectBars(_ first: Int, _ last: Int, extend: Bool, gesture: String?) {
        selected.append(first...last)
    }

    func drawChecks() async {
        asked.append("drawChecks")
    }

    func applyLayers() async {
        asked.append("applyLayers")
    }

    func notesDidChange() async {
        asked.append("notesDidChange")
    }

    func count(_ what: String) -> Int { asked.filter { $0 == what }.count }
}
