import SwiftUI

/// What the score's pen needs of the score it writes on (ADR 0031 section 3, S6): the page as it is now (a scenario test
/// puts a recording one in after the controller is made, so the pen never keeps the one there was), the piece open in
/// music-core, a change to the marks drawn from what music-core answers, and the stylus writing or not, which the root
/// follows with who takes a touch. ScoreController, the composition root, is it.
@MainActor
protocol PenScore: AnyObject {
    /// The score's page, the one way to its functions (`PageCommand`).
    var scorePage: ScorePage { get }
    /// The piece open in music-core; nil while none is.
    var pieceId: Int32? { get }
    /// A change to the marks through music-core; the answer is drawn unless `draws` is false, for the first of two calls
    /// that make one change, so the page never shows it half done. Whether music-core took it.
    @discardableResult
    func changeMarks(_ piece: Int32, _ call: PieceCore.Call, _ request: [String: Any], draws: Bool) async -> Bool
    /// The stylus writes now, or no longer (`PenModel.penOn`).
    func penTurned(_ on: Bool)
    /// Lays a colour on a passage of bars or takes the colour off it (finding 31, #1303). Answers the change made, for the Pen's
    /// history (v1.4 i-5): none where it was so already.
    func fillBars(_ span: Range<Double>, _ fill: BarFill) async -> Recolouring
    /// Makes a change of the highlights: a step's, reversed for the Pen's Undo and as it was for its Redo (v1.4 i-5). The
    /// answer is drawn unless `draws` is false, when the step's ink calls come after it and the last of them draws.
    func recolour(_ change: Recolouring, draws: Bool) async
    /// The piece's strokes now, by id.
    func inkIds() async -> Set<String>
    /// A step about to be taken back or done again is at `tick`: the notes go there first where it is out of view, for the
    /// musician to see what goes.
    func showStep(at tick: Double) async
}

/// The score's pen (ADR 0031 section 3, S6): the pen's state as last chosen on this device, whether the
/// stylus writes, a finger with it, the Pen's own steps for Undo and Redo (PenSteps; BUG-05, #521 9; its colours too since v1.4 i-5), the eraser's
/// points on their way to the page, the ink queue and how the stroke being written looks. It keeps a stroke the pen finished, rubs out as the eraser moves and
/// saves a press of it as one step, through the score it is given (`PenScore`). Who writes, selects and scrolls
/// (InkInput, InputRules) and where a point lies on the page stay ScoreController's, which hands the points in in the
/// page's pixels. The views that show the pen observe this model; a PDF's pages have their own (PdfPen).
@MainActor
final class PenModel: ObservableObject, PenHolder, PieceWorkKeeping {
    /// The pen's one tool and each tool's settings (PenState, #495 UX-06), as last chosen on this device (PenMemory): the
    /// same after PDF | Notes and when the piece opens again.
    @Published var pen = PenMemory.saved() {
        didSet {
            guard pen != oldValue else { return }
            PenMemory.keep(pen)
        }
    }
    /// Whether the stylus writes on the notes now (InputRules); turned on and off by ScoreStylus alone, which decides it.
    @Published var penOn = false {
        didSet { score?.penTurned(penOn) }
    }
    /// Whether a finger writes too, through the pencil's capsule (PolkaPencil).
    @Published var fingerOn = false {
        didSet { if fingerOn != oldValue { score?.penTurned(penOn) } }
    }
    /// Whether the Pen's Undo has a step.
    @Published private(set) var canUndo = false
    /// Whether the Pen's Redo has a step (#521 9).
    @Published private(set) var canRedo = false

    /// The score the pen writes on, set by the root once it is made.
    weak var score: PenScore?
    /// What the pen and the eraser did here, for Undo and Redo: a stroke kept, bars filled, or a press of the eraser (BUG-05, v1.4 i-5).
    let steps = PenSteps()
    /// Changes the piece's labels as a step of them has it, or its reverse (PolkaPieceLabelsModel).
    var exchangeLabels: (LabelStep) async -> Void = { _ in }
    /// The page's ink changes, one after another: strokes kept, the eraser's moves and saves, Undo.
    private let inkQueue = InkQueue()
    /// The eraser's points not yet sent to the page, in the page's pixels: their send waits in the queue.
    private final class RubSend {
        var points: [[String: Double]] = []
    }
    private var rubSend: RubSend?

    init() {
        steps.changed = { [weak self] in
            guard let self else { return }
            (canUndo, canRedo) = (steps.canUndo, steps.canRedo)
        }
    }

    /// Goes on with the steps `journal` kept of the piece, and keeps them there from now on (`PenSteps.open`), once for the piece.
    func open(_ journal: InkJournal) {
        inkQueue.then { [weak self] in
            guard let self, !self.steps.isOpen, let score = self.score else { return }
            await self.steps.open(journal, with: await score.inkIds())
        }
    }

    /// The piece is left: its steps go, and what was written stays. The pen is held until they have gone, as its screen may go first.
    func close() {
        inkQueue.then { [self] in self.steps.close() }
    }

    /// Takes back the last step, after any change still being saved: a stroke goes, a press of the eraser is put back
    /// whole, the pieces it left taken away and the marks it cut kept again (BUG-05), and the colours a step changed are
    /// as they were before it, a colour it pushed out or joined included (v1.4 i-5).
    func undo() {
        inkQueue.then { [weak self] in
            guard let self, let score = self.score, let piece = score.pieceId, let last = self.steps.last else { return }
            if let tick = last.tick { await score.showStep(at: tick) }
            self.steps.takeBack()
            // The colours first, then the ink, whose last call draws both: the step is drawn once.
            if let labels = last.labels { await self.exchangeLabels(labels.reversed) }
            await score.recolour(last.colouring.reversed, draws: !last.changesInk)
            await last.undo(remove: PieceCore.Call.inkRemove, add: .inkAdd) { call, request, draws in
                await score.changeMarks(piece, call, request, draws: draws)
            }
        }
    }

    /// Does the step undone last again (#521 9): a stroke comes back, a press of the eraser takes again what it took, and
    /// the colours change again as the step changed them (v1.4 i-5).
    func redo() {
        inkQueue.then { [weak self] in
            guard let self, let score = self.score, let piece = score.pieceId, let step = self.steps.next else { return }
            if let tick = step.tick { await score.showStep(at: tick) }
            self.steps.doAgain()
            if let labels = step.labels { await self.exchangeLabels(labels) }
            await score.recolour(step.colouring, draws: !step.changesInk)
            await step.redo(remove: PieceCore.Call.inkRemove, add: .inkAdd) { call, request, draws in
                await score.changeMarks(piece, call, request, draws: draws)
            }
        }
    }

    /// A labelled place was led to another place, or its sign within its own: a step as a stroke is, after those still being saved.
    func keep(_ labels: LabelStep) {
        inkQueue.then { [weak self] in self?.steps.record(InkStep(labels: labels)) }
    }

    /// Every stroke written and every change asked for so far is in music-core, before the piece's file is settled.
    func keepLast() async {
        await inkQueue.settled()
    }

    // MARK: - Strokes

    /// A stroke the pen finished, its points in the page's pixels with their pressure, kept as a mark in the queue's turn
    /// with the tool it was written with, unless it was a press of a sign on the page (`pressed`); `kept` runs after it, in the
    /// same turn, with how far the stroke came (the stroke drawn live is dropped).
    func keep(_ points: [[String: Double]], in piece: Int32, unless pressed: @escaping @MainActor () async -> Bool = { false },
              then kept: @escaping @MainActor (LastStroke.Step) -> Void) {
        let pen = pen
        inkQueue.then { [weak self] in
            guard let self else { return }
            if await pressed() { return kept(.sign) }
            switch pen.stroke {
            case .pen(let colour):
                kept(await self.add(piece, points, tool: "pen", colour: colour.rawValue, width: pen.pencil.width))
            case .highlighter(let colour):
                kept(await self.add(piece, points, tool: "highlighter", colour: colour.rawValue, width: pen.marker.width))
            case .eraser:
                // The eraser rubs out as it moves (`rub`); a stroke written before it was chosen is not kept.
                kept(.noTool)
            }
        }
    }

    /// The bars the stylus went over with the fill in hand (page-colouring.ts), in ticks: filled in the queue's turn, so they meet
    /// the marks as the change before left them, and kept as one step of the Pen's history (v1.4 i-5). The fill was for that
    /// movement alone, but in the capsule, where it is on until another tool.
    func fill(_ start: Double, _ end: Double) {
        guard let fill = pen.filling, end > start else { return }
        if !fingerOn { pen.endFill() }
        inkQueue.then { [weak self] in
            guard let self, let score = self.score else { return }
            let change = await score.fillBars(start..<end, fill)
            self.steps.record(InkStep(colouring: change))
        }
    }

    /// The eraser moved (InkInput, BUG-05), its points in the page's pixels: what lies within `reach` of them goes from the page
    /// at once (`motiff.rub`, #1398), and when it lifts the press is saved as one step in `piece`. Points that come while the
    /// page is still busy go together in the next send, so a fast eraser never queues up,
    /// but never with those of the press before: between two presses nothing goes.
    func rub(_ points: [[String: Double]], reach: Double, lifted: Bool, in piece: Int32?) {
        if let rubSend {
            rubSend.points += points
        } else if !points.isEmpty {
            let send = RubSend()
            send.points = points
            rubSend = send
            inkQueue.then { [weak self] in await self?.rub(send, reach: reach) }
        }
        if lifted {
            rubSend = nil
            inkQueue.then { [weak self] in await self?.endRub(piece) }
        }
    }

    /// The press of the eraser so far is none: the page has again what it took, and there is no step.
    func leaveRub(in piece: Int32?) {
        rubSend = nil
        inkQueue.then { [weak self] in
            guard let score = self?.score, (try? await score.scorePage.call(.rubEnd)) != nil, let piece else { return }
            await score.changeMarks(piece, .inkRemove, ["ids": [String]()], draws: true)
        }
    }

    /// The strokes of the pencil and the marker on the `pages`, those still being kept too (`motiff.pagesInk`).
    func strokes(on pages: ClosedRange<Int>) async -> [[String: Any]] {
        await inkQueue.settled()
        return await found(on: pages)
    }

    private func found(on pages: ClosedRange<Int>) async -> [[String: Any]] {
        let found = try? await score?.scorePage.call(.pagesInk, ["first": pages.lowerBound, "last": pages.upperBound]) as? [String: Any]
        return found?["marks"] as? [[String: Any]] ?? []
    }

    /// Every stroke of the pencil and the marker on the `pages` goes from `piece`, as one step after those asked for so far; whether any did.
    func erase(_ pages: ClosedRange<Int>, in piece: Int32) async -> Bool {
        await inkQueue.answer { [weak self] in
            guard let self else { return false }
            let step = await self.saveRub(await self.found(on: pages), [], in: piece)
            self.steps.record(step)
            return !step.isEmpty
        }
    }

    private func rub(_ send: RubSend, reach: Double) async {
        if rubSend === send { rubSend = nil }
        await score?.scorePage.send(.rub, ["points": send.points, "reach": reach])
    }

    /// The eraser lifted: what the press did is saved as one step (`ink.add` for the pieces left, `ink.remove` for the
    /// marks it took), so Undo puts it back whole.
    private func endRub(_ piece: Int32?) async {
        // The page's press ends even with no piece to save it in.
        guard let score, let cut = try? await score.scorePage.call(.rubEnd) as? [String: Any], let piece else { return }
        steps.record(await saveRub(cut["removed"] as? [[String: Any]] ?? [], cut["added"] as? [[String: Any]] ?? [], in: piece))
    }

    /// The marks a press of the eraser took and the pieces it left, saved and drawn once both are done; answers them as the
    /// press's step. Pieces music-core did not take leave the marks as they were: nothing goes that the eraser did not pass.
    private func saveRub(_ removed: [[String: Any]], _ pieces: [[String: Any]], in piece: Int32) async -> InkStep {
        guard let score, !removed.isEmpty else { return InkStep() }
        if !pieces.isEmpty, !(await score.changeMarks(piece, .inkAdd, ["strokes": pieces], draws: false)) {
            await score.changeMarks(piece, .inkRemove, ["ids": [String]()], draws: true)
            return InkStep()
        }
        guard await score.changeMarks(piece, .inkRemove, ["ids": removed.compactMap { $0["id"] as? String }], draws: true) else { return InkStep() }
        return InkStep(added: pieces.compactMap { $0["id"] as? String }, removed: removed, strokes: pieces)
    }

    /// The mark `motiff.anchor` makes goes to `ink.add` as it is, its `margin` (v0.4) with it when the page sets one; a mark
    /// music-core takes is one step. Answers how far it came, to the page's own word that it is to be seen.
    private func add(_ piece: Int32, _ points: [[String: Double]], tool: String, colour: String, width: Int) async -> LastStroke.Step {
        let request: [String: Any] = ["points": points, "tool": tool, "colour": colour, "width": width]
        guard let score, let mark = try? await score.scorePage.call(.anchor, request) as? [String: Any], let id = mark["id"] as? String
        else { return .noBar }
        guard await score.changeMarks(piece, .inkAdd, ["strokes": [mark]], draws: true) else { return .refused }
        steps.record(InkStep(added: [id], strokes: [mark]))
        return (try? await score.scorePage.call(.strokeShown, ["id": id])) as? Bool == true ? .shown : .hidden
    }

    /// How the stroke beginning now looks while it is written: as the page will draw it at this zoom (InkOutline), the
    /// pencil in its ink with the page's grain from the page's top left corner (`origin`, in the web view's coordinates),
    /// the highlighter opaque on a layer as translucent as the page's. `staffSpace` is the page's, in its pixels. The
    /// eraser draws nothing here: its ring is LiveInkView's (`erases`).
    func liveStyle(zoom: CGFloat, staffSpace: CGFloat, origin: CGPoint) -> LiveInkView.Style? {
        let space = Double(staffSpace * zoom)
        switch tool {
        case .pen(let colour):
            return LiveInkView.Style(
                colour: InkPaint.pen(colour.rawValue).uiColor,
                radius: PenSizes.pen[pen.pencil.width] * space / 2, followsPressure: true,
                grain: (origin: origin, tile: InkPaint.tile * zoom)
            )
        case .highlighter(let colour):
            return LiveInkView.Style(
                colour: InkPaint.marker(colour.rawValue).uiColor,
                radius: PenSizes.highlighter[pen.marker.width] * space / 2, followsPressure: false, alpha: PenSizes.highlighterAlpha
            )
        case .eraser:
            return nil
        }
    }
}
