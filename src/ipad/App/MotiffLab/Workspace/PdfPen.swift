import PDFKit
import UIKit

/// The pen on a PDF's pages (#1304), as the score's is PenModel: its state as last chosen on this iPad, whether the stylus writes there
/// now and a finger with it, its own steps for Undo and Redo, never the notes' (PenSteps), and the ink's changes one after another. It
/// keeps a stroke against the page it was begun on, rubs out as the eraser moves and saves a press of it as one step, through the pages
/// it is given (PdfController), which hold the strokes and draw them. Points come in the PDF view's coordinates.
@MainActor
final class PdfPen: ObservableObject, PenHolder, PieceWorkKeeping {
    /// The pen's one tool and each tool's settings, the notes' too (PenMemory).
    @Published var pen = PenMemory.saved() {
        didSet { if pen != oldValue { PenMemory.keep(pen) } }
    }
    /// Whether the stylus writes on the pages now (InputRules); turned on and off by PdfStylus alone, which decides it.
    @Published var penOn = false {
        didSet { if penOn != oldValue { applyInput() } }
    }
    /// Whether a finger writes too, through the pencil's capsule.
    @Published var fingerOn = false {
        didSet { if fingerOn != oldValue { applyInput() } }
    }
    /// A stroke is being written, or is not kept yet.
    @Published var writing = false
    @Published private(set) var canUndo = false
    @Published private(set) var canRedo = false
    /// What the pen and the eraser did here: a stroke kept, or a press of the eraser.
    let steps = PenSteps()
    /// The page of a step about to be taken back or done again is to show first.
    var showPage: (Int) async -> Void = { _ in }
    /// A stroke, or what the eraser did, could not be kept, and is gone.
    var lost: () -> Void = {}

    private let pdf: PdfController
    /// The eraser on a page while it is pressed, and the presses lifted and still being saved, shown as they left the pages.
    private var rubbing: PageEraser?
    private var closing: [PageEraser] = []
    private let inkQueue = InkQueue()

    init(_ pdf: PdfController) {
        self.pdf = pdf
        steps.changed = { [weak self] in
            guard let self else { return }
            (canUndo, canRedo) = (steps.canUndo, steps.canRedo)
        }
        pdf.shown = { [weak self] in self?.shown($0) ?? $0 }
    }

    /// Who writes and who scrolls, as on the score (InputRules): the pen's gesture, the scroll view, and the swipes, which turn the pages
    /// by as many fingers as scroll them.
    func applyInput() {
        pdf.ink.apply(InputRules(writers: InputRules.writers(open: penOn, finger: fingerOn, pencilOnly: InkInput.stylusPreferred), surface: .pdf))
        if let pan = pdf.view?.scroll?.panGestureRecognizer { pdf.pageTurns.follow(pan) }
    }

    // MARK: - Its steps

    /// Goes on with the steps `journal` kept of the piece, and keeps them there from now on (`PenSteps.open`), once for the piece.
    func open(_ journal: InkJournal) {
        inkQueue.then { [weak self] in
            guard let self, !self.steps.isOpen else { return }
            await self.steps.open(journal, with: Set(self.pdf.strokes.map(\.id)))
        }
    }

    /// The piece is left: its steps go, and what was written stays. Held until they have gone, as its screen may go first.
    func close() {
        inkQueue.then { [self] in self.steps.close() }
    }

    /// Takes back the last step, after any change still being saved: a stroke goes, a press of the eraser is put back whole (BUG-05).
    func undo() {
        inkQueue.then { [weak self] in
            guard let self, let last = self.steps.last else { return }
            if let page = last.page { await self.showPage(page) }
            self.steps.takeBack()
            await last.undo(remove: PieceCore.Call.documentInkRemove, add: .documentInkAdd) { call, request, draws in
                await self.pdf.change(call, request, draws: draws)
            }
        }
    }

    /// Does the step undone last again (#533 9): a stroke comes back, a press of the eraser takes again what it took.
    func redo() {
        inkQueue.then { [weak self] in
            guard let self, let step = self.steps.next else { return }
            if let page = step.page { await self.showPage(page) }
            self.steps.doAgain()
            await step.redo(remove: PieceCore.Call.documentInkRemove, add: .documentInkAdd) { call, request, draws in
                await self.pdf.change(call, request, draws: draws)
            }
        }
    }

    /// Every stroke written and every change asked for so far is in music-core, before the piece's file is settled.
    func keepLast() async {
        await inkQueue.settled()
    }

    // MARK: - Strokes

    /// The page under a point, with its box and its space (a hundred and twentieth of its width).
    private func page(at point: CGPoint) -> (page: PDFPage, box: CGRect, space: Double)? {
        guard let view = pdf.view, let page = view.page(for: point, nearest: true) else { return nil }
        let box = page.bounds(for: .cropBox)
        return (page, box, Double(box.width) / DocumentStroke.spacesAcross)
    }

    /// How the stroke beginning at a point looks while it is written: as the page will draw it at this zoom (InkOutline),
    /// the pencil with the grain from the page's top left corner, the marker opaque on a layer as translucent as the
    /// page's. It ends at the page's edge, and none begins off the pages. The eraser draws nothing here: its ring is LiveInkView's (`erases`).
    func liveStyle(at point: CGPoint) -> LiveInkView.Style? {
        guard let view = pdf.view, let on = page(at: point) else { return nil }
        let edge = view.convert(on.box, from: on.page)
        guard edge.contains(point) else { return nil }
        let scale = Double(view.scaleFactor)
        switch tool {
        case .pen(let colour):
            let origin = view.convert(CGPoint(x: on.box.minX, y: on.box.maxY), from: on.page)
            return LiveInkView.Style(
                colour: InkPaint.pen(colour.rawValue).uiColor,
                radius: max(0.25, PenSizes.pen[pen.pencil.width] * on.space / 2) * scale, followsPressure: true,
                grain: (origin: origin, tile: InkPaint.tile * CGFloat(scale)), edge: edge
            )
        case .highlighter(let colour):
            return LiveInkView.Style(
                colour: InkPaint.marker(colour.rawValue).uiColor,
                radius: PenSizes.highlighter[pen.marker.width] * on.space / 2 * scale, followsPressure: false,
                alpha: PenSizes.highlighterAlpha, edge: edge
            )
        case .eraser:
            return nil
        }
    }

    /// A stroke the pen finished: on the page it starts on, then kept with the tool it was written with, as one step; `kept` runs
    /// after it (the stroke drawn live is dropped).
    func keep(_ samples: [InkSample], then kept: @escaping @MainActor () -> Void) {
        guard let view = pdf.view, let document = pdf.document, let first = samples.first, let on = page(at: first.point) else { return kept() }
        let points = samples.map { (view.convert($0.point, to: on.page), $0.pressure) }
        let look: (tool: String, colour: String, size: Double)
        switch tool {
        case .pen(let ink): look = ("pen", ink.rawValue, PenSizes.pen[pen.pencil.width])
        case .highlighter(let ink): look = ("highlighter", ink.rawValue, PenSizes.highlighter[pen.marker.width])
        // The eraser rubs out as it moves (`rub`); a stroke written before it was chosen is not kept.
        case .eraser: return kept()
        }
        let stroke = DocumentStroke(id: DocumentStroke.newId(), tool: look.tool, colour: look.colour, size: look.size,
                                    page: document.index(for: on.page) + 1, box: on.box, points: points)
        inkQueue.then { [weak self] in
            defer { kept() }
            guard let self, let stroke else { return }
            guard await self.pdf.change(.documentInkAdd, ["strokes": [stroke.fields]]) else { return self.lost() }
            self.steps.record(InkStep(added: [stroke.id], strokes: [stroke.fields]))
        }
    }

    // MARK: - The eraser

    /// The strokes as the pages show them: `kept` with what the eraser did and has not saved yet.
    private func shown(_ kept: [DocumentStroke]) -> [DocumentStroke] {
        let settled = closing.reduce(kept) { $1.shown($0) }
        return rubbing?.shown(settled) ?? settled
    }

    /// The eraser moved (InkInput, BUG-05): on the page it came down on, what lies within `reach` of its points on the screen goes at
    /// once, zoomed in or not (#1398), and only that page is drawn again. When it lifts, the press is saved as one step.
    func rub(_ points: [CGPoint], reach: CGFloat, lifted: Bool) {
        if rubbing == nil, let view = pdf.view, let document = pdf.document, let first = points.first, let on = page(at: first) {
            rubbing = PageEraser(page: document.index(for: on.page) + 1, box: on.box, reach: Double(reach / view.scaleFactor))
        }
        if var eraser = rubbing, let view = pdf.view, let page = pdf.document?.page(at: eraser.page - 1) {
            let cut = eraser.move(to: points.map { view.convert($0, to: page) }, over: closing.reduce(pdf.strokes) { $1.shown($0) })
            rubbing = eraser
            if cut { pdf.markInk(on: eraser.page) }
        }
        if lifted { endRub() }
    }

    /// The press of the eraser so far is none: the page has again what it took, and there is no step.
    func leaveRub() {
        guard let eraser = rubbing else { return }
        rubbing = nil
        pdf.markInk(on: eraser.page)
    }

    /// The eraser lifted: the strokes it cut go and the pieces left are kept; until then the pages show the press as it left them.
    private func endRub() {
        guard let eraser = rubbing else { return }
        rubbing = nil
        guard !eraser.removed.isEmpty else { return }
        closing.append(eraser)
        inkQueue.then { [weak self] in
            guard let self else { return }
            let step = await self.replace(eraser.removed, with: eraser.pieces)
            self.closing.removeFirst()
            self.steps.record(step)
            self.pdf.markPages()
        }
    }

    /// The strokes taken and the pieces left of them, saved; answers them as one step, none where music-core did not take them, and
    /// then the strokes stay.
    private func replace(_ removed: [DocumentStroke], with pieces: [DocumentStroke]) async -> InkStep {
        guard !removed.isEmpty else { return InkStep() }
        if !pieces.isEmpty, !(await pdf.change(.documentInkAdd, ["strokes": pieces.map(\.fields)], draws: false)) {
            lost()
            return InkStep()
        }
        guard await pdf.change(.documentInkRemove, ["ids": removed.map(\.id)]) else {
            lost()
            return InkStep()
        }
        return InkStep(added: pieces.map(\.id), removed: removed.map(\.fields), strokes: pieces.map(\.fields))
    }

    // MARK: - A whole page

    /// The strokes of the pencil and the marker on the `pages`, those still being kept too.
    func strokes(on pages: ClosedRange<Int>) async -> [DocumentStroke] {
        await inkQueue.settled()
        return pdf.strokes.filter { pages.contains($0.page) }
    }

    /// Every stroke of the pencil and the marker on the `pages` goes, as one step after those asked for so far; whether any did.
    func erase(_ pages: ClosedRange<Int>) async -> Bool {
        await inkQueue.answer { [weak self] in
            guard let self else { return false }
            let step = await self.replace(self.pdf.strokes.filter { pages.contains($0.page) }, with: [])
            self.steps.record(step)
            return !step.isEmpty
        }
    }
}
