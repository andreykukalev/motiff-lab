import SwiftUI

/// What the score's pen needs of the score it writes on (ADR 0031 section 3, S6): the page as it is now (a scenario test
/// puts a recording one in after the controller is made, so the pen never keeps the one there was), the piece open in
/// music-core, a change to the marks drawn from what music-core answers, and the Pen turned on or off, which the root
/// follows with who writes and scrolls, the roll and the page. ScoreController, the composition root, is it.
@MainActor
protocol PenScore: AnyObject {
    /// The score's page, the one way to its functions (`PageCommand`).
    var scorePage: ScorePage { get }
    /// The piece open in music-core; nil while none is.
    var pieceId: Int32? { get }
    /// A change to the marks through music-core; the answer is drawn unless `draws` is false, for the first of two calls
    /// that make one change, so the page never shows it half done.
    func changeMarks(_ piece: Int32, _ call: PieceCore.Call, _ request: [String: Any], draws: Bool) async
    /// The Pen was turned on or off (`PenModel.penOn`).
    func penTurned(_ on: Bool)
    /// The pen's tool became or stopped being the colour bars, or their colour changed (`PenState.colouring`): who
    /// writes and who colours through the page follow.
    func colouringChanged()
    /// Colours a passage in a colour of the bars (finding 31): the highlights there become that colour, or, where it was
    /// all that colour already, the colour goes. Answers the change made, for the Pen's history (v1.4 i-5).
    func colourBars(_ span: Range<Double>, in colour: String) async -> Recolouring
    /// Takes the colour from these stretches, whatever it is (the eraser over highlights); answers the change made, drawn
    /// unless `draws` is false, when the press's ink calls come after it and the last of them draws.
    func uncolourBars(_ spans: [Range<Double>], draws: Bool) async -> Recolouring
    /// Makes a change of the highlights: a step's, reversed for the Pen's Undo and as it was for its Redo (v1.4 i-5). The
    /// answer is drawn unless `draws` is false, when the step's ink calls come after it and the last of them draws.
    func recolour(_ change: Recolouring, draws: Bool) async
    /// The player's own fingers as the marks have them now, by note id (v1.10).
    var ownFingers: [String: Int] { get }
    /// Sets the player's own fingers as the change says, kept in the project, and draws them (v1.10): a step's, reversed for
    /// the Pen's Undo and as it was for its Redo.
    func changeFingers(_ change: FingerChange) async
}

/// The score's pen (ADR 0031 section 3, S6): the pen's state as last chosen on this device, the bar's Pen, the pencil
/// palette, the Pen's own history for Undo and Redo (BUG-05, #521 9; its colours too since v1.4 i-5), the eraser's
/// points on their way to the page, the ink queue and how the stroke being written looks. It keeps a stroke the pen finished, rubs out as the eraser moves and
/// saves a press of it as one step, through the score it is given (`PenScore`). Who writes, selects and scrolls
/// (InkInput, InputRules) and where a point lies on the page stay ScoreController's, which hands the points in in the
/// page's pixels. The views that show the pen observe this model; a PDF's pages have their own (PdfController).
@MainActor
final class PenModel: ObservableObject, PenHolder {
    /// The pen's one tool and each tool's settings (PenState, #495 UX-06), as last chosen on this device (PenMemory): the
    /// same after PDF | Notes and when the piece opens again.
    @Published var pen = PenMemory.saved() {
        didSet {
            guard pen != oldValue else { return }
            PenMemory.keep(pen)
            if pen.colouring != oldValue.colouring { score?.colouringChanged() }
        }
    }
    /// The bar's Pen (0018 section 5): while it is on, the Pencil writes; on an iPad without a stylus one finger writes
    /// and two fingers scroll, so the score takes marks with or without a Pencil (InputRules).
    @Published var penOn = false {
        didSet { score?.penTurned(penOn) }
    }
    /// The pencil palette, opened by the Pencil's double tap or squeeze (#479 item 8); nil while it is closed.
    @Published var pencilPalette: PencilPaletteCall?
    /// Whether the Pen's Undo has a step.
    @Published private(set) var canUndo = false
    /// Whether the Pen's Redo has a step (#521 9).
    @Published private(set) var canRedo = false

    /// The score the pen writes on, set by the root once it is made.
    weak var score: PenScore?
    /// The score has bars to colour: every tool.
    var tools: [ActiveTool] { ActiveTool.allCases }
    /// What the pen and the eraser did here, newest last, for Undo and Redo: a stroke kept, a passage the colour bars
    /// coloured, or a press of the eraser with the colour it took (BUG-05, v1.4 i-5).
    private var steps = InkHistory()
    /// The page's ink changes, one after another: strokes kept, the eraser's moves and saves, Undo.
    private let inkQueue = InkQueue()
    /// The eraser's points not yet sent to the page, in the page's pixels, and whether a send is waiting in the queue.
    private var rubPoints: [[String: Double]] = []
    private var rubQueued = false

    /// Takes back the last step, after any change still being saved: a stroke goes, a press of the eraser is put back
    /// whole, the pieces it left taken away and the marks it cut kept again (BUG-05), and the colours a step changed are
    /// as they were before it, a colour it pushed out or joined included (v1.4 i-5).
    func undo() {
        undoStep(only: nil)
    }

    /// Takes back the step that made `fingers`, a change of the player's fingers, while it is still the last (the toast
    /// after a suggestion kept, v1.10, whose «Отменить» works with the Pen off); nothing otherwise.
    func undo(fingers: FingerChange) {
        undoStep(only: fingers)
    }

    private func undoStep(only fingers: FingerChange?) {
        inkQueue.then { [weak self] in
            guard let self, let score = self.score, let piece = score.pieceId, fingers == nil || self.steps.last?.fingers == fingers,
                  let last = self.steps.undo() else { return }
            self.inkStepsChanged()
            // A change of the fingers is a step of its own (v1.10): the fingers as they were.
            if !last.fingers.isEmpty { return await score.changeFingers(last.fingers.reversed) }
            // The colours first, then the ink, whose last call draws both: the step is drawn once.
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
            guard let self, let score = self.score, let piece = score.pieceId, let step = self.steps.redo() else { return }
            self.inkStepsChanged()
            if !step.fingers.isEmpty { return await score.changeFingers(step.fingers) }
            await score.recolour(step.colouring, draws: !step.changesInk)
            await step.redo(remove: PieceCore.Call.inkRemove, add: .inkAdd) { call, request, draws in
                await score.changeMarks(piece, call, request, draws: draws)
            }
        }
    }

    /// The player's own fingers changed as `wanted` asks (v1.10: «Оставить», the pad), in the queue's turn so the change is
    /// made against the fingers as the change before left them (as `colour`), kept as one step of the Pen's history, which
    /// its Undo takes back and its Redo does again, and set; `then` gets the change once it is set, or nil when it would
    /// change nothing then (no step, nothing set), so the score still tells its page.
    func setFingers(_ wanted: FingerChange, then made: @escaping @MainActor (FingerChange?) -> Void) {
        inkQueue.then { [weak self] in
            guard let self, let score = self.score else { return }
            let change = FingerChange(setting: wanted.setting, from: score.ownFingers)
            guard !change.isEmpty else { return made(nil) }
            self.record(InkStep(fingers: change))
            await score.changeFingers(change)
            made(change)
        }
    }

    /// Keeps a step that changed something in the Pen's history, and Undo and Redo follow.
    private func record(_ step: InkStep) {
        guard !step.isEmpty else { return }
        steps.record(step)
        inkStepsChanged()
    }

    private func inkStepsChanged() {
        canUndo = steps.canUndo
        canRedo = steps.canRedo
    }

    // MARK: - Strokes

    /// A stroke the pen finished, its points in the page's pixels with their pressure, kept as a mark in the queue's turn
    /// with the tool it was written with; `kept` runs after it, in the same turn (the root drops the stroke drawn live).
    func keep(_ points: [[String: Double]], in piece: Int32, then kept: @escaping @MainActor () -> Void) {
        let pen = pen
        inkQueue.then { [weak self] in
            guard let self else { return }
            switch pen.stroke {
            case .pen(let colour):
                await self.add(piece, points, tool: "pen", colour: colour.rawValue, width: pen.pencil.width)
            case .highlighter:
                await self.add(piece, points, tool: "highlighter", colour: "amber", width: pen.marker.width)
            case .colour, .eraser:
                // The eraser rubs out as it moves (`rub`) and the colour bars colour through the page (`colour`); a stroke
                // written before either was chosen is not kept.
                break
            }
            kept()
        }
    }

    /// A passage the colour bars coloured on the page (finding 31), in ticks, in the colour chosen, in the queue's turn so
    /// it meets the marks as the change before left them, kept as one step of the Pen's history (v1.4 i-5); nothing while
    /// the colour bars are not the tool.
    func colour(_ start: Double, _ end: Double) {
        guard let colour = pen.colouring, end > start else { return }
        inkQueue.then { [weak self] in
            guard let self, let score = self.score else { return }
            let change = await score.colourBars(start..<end, in: colour.rawValue)
            self.record(InkStep(colouring: change))
        }
    }

    /// The eraser moved (InkInput, BUG-05), its points in the page's pixels: the page takes the marks under it at once
    /// (`motiff.rub`), cutting them where it passes (#479 item 7), with nothing drawn for the eraser itself; when it lifts,
    /// the press is saved as one step in `piece`. Points that come while the page is still busy go together in the next
    /// send, so a fast eraser never queues up.
    func rub(_ points: [[String: Double]], lifted: Bool, in piece: Int32?) {
        rubPoints += points
        if !rubQueued, !rubPoints.isEmpty {
            rubQueued = true
            inkQueue.then { [weak self] in await self?.sendRub() }
        }
        if lifted {
            inkQueue.then { [weak self] in await self?.endRub(piece) }
        }
    }

    private func sendRub() async {
        rubQueued = false
        let points = rubPoints
        rubPoints = []
        guard !points.isEmpty, let score else { return }
        await score.scorePage.send(.rub, ["points": points])
    }

    /// The eraser lifted: what the press did is saved as one step (`ink.add` for the pieces left, `ink.remove` for the
    /// marks it cut), and so is the colour it passed over (finding 31: the page's `uncoloured`, in ticks), in the same step
    /// (v1.4 i-5): Undo puts it back whole. The colour goes first, then the ink, whose last call draws both: the press is
    /// drawn once, as its Undo and Redo are.
    private func endRub(_ piece: Int32?) async {
        // The page's press ends even with no piece to save it in.
        guard let score, let cut = try? await score.scorePage.call(.rubEnd) as? [String: Any], let piece else { return }
        let removed = cut["removed"] as? [[String: Any]] ?? []
        let uncoloured = (cut["uncoloured"] as? [[String: Any]] ?? []).compactMap { span -> Range<Double>? in
            guard let start = (span["start"] as? NSNumber)?.doubleValue, let end = (span["end"] as? NSNumber)?.doubleValue, end > start else { return nil }
            return start..<end
        }
        var colouring = Recolouring()
        if !uncoloured.isEmpty { colouring = await score.uncolourBars(uncoloured, draws: removed.isEmpty) }
        var step = await saveRub(removed, cut["added"] as? [[String: Any]] ?? [], in: piece)
        step.colouring = colouring
        record(step)
    }

    /// The marks a press of the eraser cut and the pieces it left, saved and drawn once both are done; answers them as the
    /// press's step.
    private func saveRub(_ removed: [[String: Any]], _ pieces: [[String: Any]], in piece: Int32) async -> InkStep {
        guard let score, !removed.isEmpty else { return InkStep() }
        if !pieces.isEmpty {
            await score.changeMarks(piece, .inkAdd, ["strokes": pieces], draws: false)
        }
        await score.changeMarks(piece, .inkRemove, ["ids": removed.compactMap { $0["id"] as? String }], draws: true)
        return InkStep(added: pieces.compactMap { $0["id"] as? String }, removed: removed, strokes: pieces)
    }

    /// The mark `motiff.anchor` makes goes to `ink.add` as it is, its `margin` (v0.4) with it when the page sets one.
    private func add(_ piece: Int32, _ points: [[String: Double]], tool: String, colour: String, width: Int) async {
        guard let score else { return }
        let request: [String: Any] = ["points": points, "tool": tool, "colour": colour, "width": width]
        guard let mark = try? await score.scorePage.call(.anchor, request) as? [String: Any],
              let id = mark["id"] as? String
        else { return }
        record(InkStep(added: [id], strokes: [mark]))
        await score.changeMarks(piece, .inkAdd, ["strokes": [mark]], draws: true)
    }

    /// How the stroke beginning now looks while it is written: as the page will draw it at this zoom (InkOutline), the
    /// pencil in its ink with the page's grain from the page's top left corner (`origin`, in the web view's coordinates),
    /// the highlighter opaque on a layer as translucent as the page's. `staffSpace` is the page's, in its pixels. The
    /// eraser draws nothing: what it takes goes from the page as it moves (BUG-05).
    func liveStyle(zoom: CGFloat, staffSpace: CGFloat, dark: Bool, origin: CGPoint) -> LiveInkView.Style? {
        let theme = UITraitCollection(userInterfaceStyle: dark ? .dark : .light)
        let space = Double(staffSpace * zoom)
        switch tool {
        case .pen(let colour):
            return LiveInkView.Style(
                colour: DesignTokens.dynamicColor("ink-\(colour.rawValue)").resolvedColor(with: theme),
                radius: PenSizes.pen[pen.pencil.width] * space / 2, followsPressure: true,
                grain: (origin: origin, tile: InkPaint.tile * zoom)
            )
        case .highlighter:
            return LiveInkView.Style(
                colour: DesignTokens.dynamicColor("amber").resolvedColor(with: theme),
                radius: PenSizes.highlighter[pen.marker.width] * space / 2, followsPressure: false, alpha: PenSizes.highlighterAlpha
            )
        case .colour, .eraser:
            return nil
        }
    }
}
