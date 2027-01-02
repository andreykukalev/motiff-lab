import Combine
import UIKit

/// The stylus on a PDF's pages (behavior.md, 4.11.9; #1304), the same as on the notes (SheetStylus) but for what a PDF has not got: no
/// bars to fill, no places and no labels to lead, so its palette has no fill, nothing of the page is pressed by a dot, and a stroke is
/// kept against the page alone. It points as a finger does until the pencil is on, or always writes with
/// «Стилус сразу пишет», wherever the pages are open for writing. It decides whether they are (`opens`, the one writer of `PdfPen.penOn`). Its steps
/// are the PDF's own and go on while the piece is open, whichever of the piece's two views shows.
@MainActor
final class PdfStylus: SheetStylus {
    let hand = StylusHand()
    let side = StylusSide()
    let panel = PencilPanel()
    let palette = StylusPalette(items: StylusPalette.Item.onPdf)
    let hint = StylusHint()
    /// The pages' pen.
    let writes: PdfPen
    /// The pages are not in view, or something stands over them or in their place; told by their screen.
    var away = true {
        didSet { if away != oldValue { look() } }
    }
    var tells = StylusTells()
    /// Goes to a page, as one chosen on the map.
    var goes: (Int) -> Void = { _ in }
    let leading = false

    let pdf: PdfController
    /// Whose pages they are: not written on where it is opened only to read (0026), and its steps are kept by its own id, which the
    /// pages themselves know only without notes.
    private let piece: OpenPiece
    private lazy var palm = PalmTouches(hand: hand)
    private var following: Set<AnyCancellable> = []
    private var written: Task<Void, Never>?

    var pen: (any PenHolder)? { writes }
    var ink: InkInput? { pdf.ink }

    init(_ pdf: PdfController, of piece: OpenPiece) {
        self.pdf = pdf
        self.piece = piece
        writes = PdfPen(pdf)
        if !StylusHand.used { writes.pen.writeOnChoosing() }
        palette.follow(self)
        writes.steps.stepped = { [weak self] in self?.stepped($0, $1) }
        writes.showPage = { [weak self] in await self?.showStep(on: $0) }
        pdf.attached = { [weak self] in self?.stands(over: $0) }
        let ink = pdf.ink
        ink.pencil.perform = { [weak self] in self?.gestured($0, at: $1) }
        ink.style = { [weak self] point in self.flatMap { $0.palette.took ? nil : $0.writes.liveStyle(at: point) } }
        ink.ended = { [weak self] samples in self?.wrote(samples) }
        ink.rubs = { [weak self] in self.map { $0.writes.tool == .eraser && !$0.palette.took } ?? false }
        ink.rubbed = { [weak self] in self?.rubbed($0, reach: $1, lifted: $2, press: $3) }
        ink.unrubbed = { [weak self] in self?.writes.leaveRub() }
        ink.hover.look = { [weak self] in self?.hovers(at: $0) }
        ink.penDown = { [weak self] in self?.pressed($0, byPencil: $1) }
        pdf.$page.combineLatest(pdf.$lastPage) { [$0, $1] }.removeDuplicates().dropFirst().sink { [weak self] _ in self?.palette.pageTurned() }.store(in: &following)
        writes.$pen.dropFirst().sink { [weak self] _ in self?.panel.used() }.store(in: &following)
        // Read on the next turn of the main queue, once the change each tells of is made.
        StylusAtOnce.shared.$on.dropFirst().receive(on: DispatchQueue.main).sink { [weak self] _ in self?.applyInput() }.store(in: &following)
        pdf.$document.receive(on: DispatchQueue.main).sink { [weak self] _ in self?.look() }.store(in: &following)
    }

    /// The pages' view is made, a new one each time they come on the screen: what scrolls it, and its keys and gestures.
    private func stands(over view: BarPdfView) {
        view.pageKeys.steps.keeper = self
        // Two fingers' double tap, unless a palm made it.
        pdf.pageTurns.restores = { [weak view, hand] in view?.paging != nil && !hand.rests }
        if let scroll = view.scroll {
            palm.follow(scroll)
            palette.follow(scroll)
        }
        writes.applyInput()
    }

    /// Whether the pages are open for writing: not while they are covered or read at sight, nor on a piece opened only to read.
    var opens: Bool { pdf.document != nil && !piece.readOnly && !away }

    /// Looks again whether the pages are open for writing, and turns the pen on or off as they are.
    private func look() {
        if !opens {
            writes.stopDrawing()
            panel.sheetChanged()
            palette.close()
        }
        guard writes.penOn != opens else { return }
        // What was chosen on the notes meanwhile.
        if opens { writes.pen = PenMemory.saved() }
        writes.penOn = opens
        if opens, let own = piece.own?.id { writes.open(InkJournal(piece: own, file: InkJournal.pages)) }
    }

    /// The piece's screen goes: what was written stays. Ends once the last stroke is kept.
    func leave() async { await keepLast() }

    /// The page of a step about to go or to come back: the sheet goes there first where it is out of view, and stands long enough for the
    /// musician to see what does.
    private func showStep(on page: Int) async {
        guard !pdf.inView.contains(page) else { return }
        palette.sheetGoes()
        goes(page)
        try? await Task.sleep(for: .seconds(PolkaStylusMeasure.backGoes))
    }

    // MARK: - What the stylus does on the pages

    /// The stylus or a finger that writes came to the page (`down`) or left it.
    private func pressed(_ down: Bool, byPencil: Bool) {
        written?.cancel()
        if down {
            writes.writing = true
            _ = came(pdf.ink.stroke, byPencil: byPencil)
        } else {
            hand.stylus(down: false)
            panel.used()
            // Until it is kept; where the stylus writes at once, until the time the pencil would be on unused (E-stylus-52).
            written = Task {
                await writes.keepLast()
                if StylusAtOnce.shared.on { try? await Task.sleep(for: .seconds(PolkaBehavior.penIdleOff)) }
                if !Task.isCancelled, !pdf.ink.down { writes.writing = false }
            }
        }
    }

    /// What the stylus over the glass would do at `point`: nothing to show where it does not write or while the palette is open.
    private func hovers(at point: CGPoint) -> InkHover.Look? {
        guard writes.writers.contains(.stylus), !pdf.ink.down, palette.open == nil else { return nil }
        return writes.tool == .eraser ? .eraser : writes.liveStyle(at: point).map(InkHover.Look.stroke)
    }

    func leads() {}

    func applyInput() { writes.applyInput() }

    /// Whether a dot took the panels away instead of staying (`PencilPanel`): a PDF's page is paper everywhere.
    private func takesAway(_ samples: [InkSample]) -> Bool {
        guard panel.stands, InkSample.isDot(samples, within: PolkaStylusMeasure.stroke) else { return false }
        panel.paperTouched()
        return true
    }

    /// A stroke written: kept, and over the page until the page draws it as kept. A dot beside the open palette only closes it.
    private func wrote(_ samples: [InkSample]) {
        let live = pdf.ink.live
        if palette.onlyClosed(samples) || takesAway(samples) { return live.dropOldest() }
        writes.keep(samples) { live.dropOldest() }
    }

    /// The eraser moved. A dot that closed the palette took nothing.
    private func rubbed(_ points: [CGPoint], reach: CGFloat, lifted: Bool, press: [InkSample]) {
        if lifted, palette.onlyClosed(press) || takesAway(press) { return writes.leaveRub() }
        writes.rub(points, reach: reach, lifted: lifted)
    }
}
