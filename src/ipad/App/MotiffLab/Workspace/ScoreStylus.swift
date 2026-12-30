import Combine
import UIKit
import WebKit

/// The stylus on the notes (kit «Полка»: canvas ST-01; design/polka/behavior.ru.md, 4.11.9). It has no modes: it writes from
/// its first touch wherever the notes are open for writing, with the last tool, the panels shown or away, and the finger does
/// all the rest. A type of its own that the controller holds (`ScoreController.stylus`): it decides whether the notes are open
/// for writing (`opens`, the one writer of `PenModel.penOn`, which who takes a touch follows: InputRules), hands what was
/// written to the pen in the page's pixels, tells a dot from a press of a sign, knows what the hand did just before (`hand`),
/// takes back and does again what the pen did, by the buttons on the page's margin (`margin`), the iPad's gestures and the
/// keyboard, for as long as the piece is open, and changes the tool by the palette at its tip (`palette`).
@MainActor
final class ScoreStylus: StepsKeeper {
    /// The hand beside the stylus: what it does on the sheet is put back when the stylus comes at once after it.
    let hand = StylusHand()
    /// «Назад», «вперёд» and the eraser's sign beside the notes.
    let margin = StylusMargin()
    /// Whether a stylus has written on this iPad since 2.0: an eraser chosen before it, by the old pen, is none of its.
    static let usedKey = "motiff.stylus.used"
    /// What the hand's touches chose on the notes, asked of every event of the page first.
    private(set) lazy var palm = PalmTouches(hand: hand)
    /// An edge of the place or a label's word led by it.
    let lead = StylusLead()
    /// The rings at the place's edges, which it moves them by.
    let rings = PlaceRings()
    /// The palette at its tip, and the one hint of it.
    let palette = StylusPalette()
    let hint = StylusHint()
    /// Something of the piece's stands over the notes in their place (PolkaPlacesBeside); told by the piece's screen.
    var notesAway = false {
        didSet { look() }
    }
    /// A step was taken back or done again, for who cannot see it.
    var said: (InkStep.Kind, InkHistory.Move) -> Void = { _, _ in }
    /// A line the musician wrote could not be kept, and is gone.
    var lost: () -> Void = {}
    /// The stroke being written, for «О приложении».
    private var writing: LastStroke?
    /// The score written on; set once, by the controller that holds this.
    private weak var score: ScoreController?
    private var following: Set<AnyCancellable> = []
    /// The piece's steps are on their way from the disk, or here.
    private var stepsOpen = false
    /// The press of the eraser now began where the drawings were hidden: it shows them and takes nothing it could not show.
    private var onlyShows = false

    /// Follows the score: its pen's strokes, and all that opens and closes the notes for writing. Once, as the score is made.
    func follow(_ score: ScoreController) {
        self.score = score
        palm.score = score
        palm.follow(score.webView.scrollView)
        lead.follow(score)
        rings.follow(score)
        palette.follow(score)
        if !UserDefaults.standard.bool(forKey: Self.usedKey) { score.penModel.pen.writeOnChoosing() }
        score.penModel.stepped = { [weak self] in self?.stepped($0, $1) }
        margin.clear = { [weak self] in await self?.clear(of: $0) ?? 0 }
        score.ink.pencil.perform = { [weak self] in self?.gestured($0, at: $1) }
        score.$pages.removeDuplicates().dropFirst().sink { [weak self] _ in self?.pageTurned() }.store(in: &following)
        let ink = score.ink
        ink.style = { [weak self] point in self.flatMap { $0.taken(point) ? nil : $0.liveStyle } }
        ink.ended = { [weak self] samples in self?.wrote(samples) }
        ink.rubs = { [weak self] in self?.rubs ?? false }
        ink.rubbed = { [weak self] points, lifted in self?.rubbed(points, lifted: lifted) }
        ink.unrubbed = { [weak self, weak score] in
            self?.onlyShows = false
            score?.penModel.leaveRub(in: score?.piece?.id)
        }
        ink.hover.look = { [weak self] in self?.hovers(at: $0) }
        ink.penDown = { [weak self] down in self?.pressed(down) }
        // Read on the next turn of the main queue, once the change each tells of is made.
        Publishers.MergeMany(
            score.$shown.map { _ in }.eraseToAnyPublisher(), score.keyModel.objectWillChange.map { _ in }.eraseToAnyPublisher(),
            score.phraseSigns.$tool.map { _ in }.eraseToAnyPublisher(),
            score.fingering.model.$taking.map { _ in }.eraseToAnyPublisher(), score.labelSigns.$moving.map { _ in }.eraseToAnyPublisher()
        )
        .receive(on: DispatchQueue.main).sink { [weak self] _ in self?.look() }.store(in: &following)
    }

    /// Whether the notes are open for writing. Not while they are covered, or something stands in their place, or
    /// read at sight; not on notes that are not the written ones (a draft, another source's, another key); nor while the app waits
    /// for a place to be shown (a phrase's boundary, a note for a digit of the fingers' tool, a label's new bar). There the stylus does what a finger does.
    var opens: Bool {
        guard let score, score.shown, let piece = score.piece, !piece.shownOnly, piece.draft == nil else { return false }
        return score.penRefusal == nil && !notesAway && !score.covered && !score.concertWanted && !score.phraseSigns.tool
            && score.fingering.model.taking != .tool && score.labelSigns.moving == nil
    }

    /// Whether an event of the page is the stylus' or its hand's, and nothing more is to be done with it: an edge touched, which
    /// brings the rings, though not under a resting palm; and what the palm did.
    func takes(_ event: PageEvent) -> Bool {
        if !hand.rests, palette.takes(event) { return true }
        guard case .edgeTouched = event else { return palm.takes(event) }
        if !hand.rests || lead.what != nil { rings.come() }
        return true
    }

    /// The sound starts: what stands on the sheet for the stylus goes.
    func soundStarts() {
        margin.hide()
        rings.go()
    }

    /// Looks again whether the stylus writes (`opens`), and turns the pen on or off as it does.
    func look() {
        guard let score, score.penModel.penOn != opens else { return }
        score.penModel.penOn = opens
        if !opens {
            palette.close()
            score.penModel.pen.endFill()
        }
        if opens, !stepsOpen, let own = score.piece?.own?.id {
            stepsOpen = true
            score.penModel.open(InkJournal(piece: own))
        }
    }

    /// The musician leaves the piece, for the library or another one: what was written stays, and its steps go.
    func leave() {
        margin.hide()
        score?.penModel.close()
    }

    // MARK: - Back, forward and the eraser

    var canGoBack: Bool { score.map { $0.penModel.penOn && $0.penModel.canUndo } ?? false }
    var canGoForward: Bool { score.map { $0.penModel.penOn && $0.penModel.canRedo } ?? false }

    /// «Назад»: the last step of the pen's is taken back; again, the one before it.
    func back() {
        guard canGoBack else { return }
        score?.penModel.undo()
    }

    /// «Вперёд»: the step taken back last is done again.
    func forward() {
        guard canGoForward else { return }
        score?.penModel.redo()
    }

    /// The eraser's sign tapped: the stylus writes again with what it wrote with before the eraser.
    func leaveEraser() {
        score?.penModel.pen.writeOnChoosing()
    }

    /// The Pencil's double tap or squeeze where it writes, as the iPad's Settings say: another tool, or the palette at the tip.
    /// None while a stroke is written: a finger slips on the barrel then, and the stroke keeps its tool.
    private func gestured(_ action: PencilGesture.Action, at pose: PencilPose) {
        guard let score, score.penModel.penOn, !score.ink.down else { return }
        switch action {
        case .eraser: takesTool { $0.toggleEraser() }
        case .previous: takesTool { $0.choosePrevious() }
        case .palette: palette.squeezed(at: StylusPalette.Tip(at: pose.tip, barrel: pose.barrel))
        case .nothing: return
        }
    }

    /// The palette's eraser.
    func takeEraser() {
        takesTool { $0.choose(.eraser) }
    }

    /// Another tool is taken in hand; the eraser's sign finds its place on the margin.
    private func takesTool(_ choose: (inout PenState) -> Void) {
        guard let pen = score?.penModel else { return }
        choose(&pen.pen)
        UserDefaults.standard.set(true, forKey: Self.usedKey)
        if pen.tool == .eraser, !margin.shows { Task { await margin.place() } }
    }

    /// The pen made a step, or took one back or did it again: the margin shows its buttons, and the very first stroke brings the hint.
    private func stepped(_ kind: InkStep.Kind, _ move: InkHistory.Move) {
        Task { await margin.show() }
        if move != .made {
            said(kind, move)
        } else if kind == .stroke {
            hint.wrote()
        }
    }

    /// Another page shows. The palette stays where the sheet went there for its «назад».
    private func pageTurned() {
        Task {
            if !margin.went { palette.sheetChanged() }
            await margin.pageTurned()
        }
    }

    /// The step of the pen's at `tick` is about to go or to come back: the sheet goes there first where it is out of view, and
    /// stands long enough for the musician to see what does.
    func showStep(at tick: Double) async {
        guard let score, let went = try? await score.scorePage.call(.showStep, ["start": tick]), went as? Bool != false else { return }
        if let bar = went as? [String: Double], let x = bar["x"], let y = bar["y"] { centre(CGPoint(x: x, y: y), in: score.webView.scrollView) }
        margin.sheetGoes()
        try? await Task.sleep(for: .seconds(PolkaStylusMeasure.backGoes))
    }

    /// Zoomed in, only the scroll view moves the sheet: a point in the page's pixels to its middle, as near as it goes.
    private func centre(_ point: CGPoint, in sheet: UIScrollView) {
        let size = sheet.bounds.size, zoom = sheet.zoomScale
        sheet.scrollRectToVisible(CGRect(x: point.x * zoom - size.width / 2, y: point.y * zoom - size.height / 2, width: size.width, height: size.height),
                                  animated: true)
    }

    /// The first of the boxes, in the web view, clear of the page's signs (page-stylus.ts `freeSpot`).
    private func clear(of boxes: [CGRect]) async -> Int {
        guard let score, score.shown else { return 0 }
        let web = score.webView
        let spots = boxes.map { box -> [String: Double] in
            let from = web.pagePoint(CGPoint(x: box.minX, y: box.minY)), to = web.pagePoint(CGPoint(x: box.maxX, y: box.maxY))
            return ["left": from["x"] ?? 0, "top": from["y"] ?? 0, "right": to["x"] ?? 0, "bottom": to["y"] ?? 0]
        }
        guard let free = try? await score.scorePage.call(.freeSpot, ["spots": spots]) else { return 0 }
        return (free as? NSNumber)?.intValue ?? 0
    }

    // MARK: - What the stylus does on the sheet

    /// The stylus came to the sheet (`down`) or left it: the page stands and hears no hand meanwhile (#521 10; page-sounding.ts
    /// `writing`), and what the hand did just before is put back.
    private func pressed(_ down: Bool) {
        hand.stylus(down: down)
        if down, let gesture = score?.ink.stroke, gesture.byPencil {
            hint.squeezes = gesture.turns && PencilGestures.squeezeOpensPalette
            if let point = gesture.samples.first?.point, !lead.takes(point) { rings.go() }
            margin.writes(leaning: gesture.lean)
            UserDefaults.standard.set(true, forKey: Self.usedKey)
            if score?.penModel.tool != .eraser {
                writing = LastStroke()
                writing?.came(to: .began)
            }
        } else if !down {
            // Not handed over (`wrote`) before the stylus was gone.
            writing?.came(to: .letGo)
            writing = nil
        }
        guard let score, score.shown else { return }
        Task { await score.scorePage.send(.writing, ["on": down]) }
    }

    /// Whether a stroke that began at `point` is none: it leads something, or its touch opened the palette.
    private func taken(_ point: CGPoint) -> Bool {
        palette.took || lead.takes(point)
    }

    /// Whether the stroke beginning now rubs out: the eraser is in hand and leads no edge.
    private var rubs: Bool {
        guard let score, score.penModel.tool == .eraser else { return false }
        return !(score.ink.stroke.samples.first.map { taken($0.point) } ?? false)
    }

    /// What the stylus over the glass would do at `point`: nothing to show where it does not write or while the palette is open.
    private func hovers(at point: CGPoint) -> InkHover.Look? {
        guard let score, score.penModel.penOn, !score.ink.down, palette.open == nil, !lead.takes(point) else { return nil }
        return score.penModel.tool == .eraser ? .eraser : liveStyle.map(InkHover.Look.stroke)
    }

    /// The stroke leads a sign of the page (StylusLead) or opens the palette, and leaves nothing.
    func leads() {
        writing?.came(to: .sign)
        writing = nil
    }

    /// A stroke written, its points in the web view's coordinates: in the page's pixels, then kept as a mark, in the margins
    /// too (`anchorMark` and `placeMark` in pencil-marks.ts). Lifted where it came down on a sign (the page's `pressSign`), it
    /// pressed the sign and leaves nothing, as a dot beside the open palette only closes it. The stroke stays over the page until the page draws it as kept, and drawings hidden
    /// in the notes show again with it. A stroke that could not be kept is told (`lost`).
    func wrote(_ samples: [InkSample]) {
        let stroke = writing
        writing = nil
        let ended: @MainActor (LastStroke.Step) -> Void = { [weak self] step in
            self?.score?.ink.live.dropOldest()
            stroke?.came(to: step)
            if step.isLost { self?.lost() }
        }
        guard let score, let piece = score.piece, score.shown, !samples.isEmpty else { return ended(.noBar) }
        let points: [[String: Double]] = samples.map { sample in
            var point = score.webView.pagePoint(sample.point)
            point["pressure"] = sample.pressure
            return point
        }
        let dot = InkSample.isDot(samples, within: PolkaStylusMeasure.stroke) ? points.first : nil
        if palette.onlyClosed(samples) { return ended(.sign) }
        score.penModel.keep(points, in: piece.id, unless: { [self, weak score] in
            if let dot, (try? await score?.scorePage.call(.pressSign, dot)) as? Bool == true { return true }
            self.showDrawings()
            return false
        }, then: ended)
    }

    /// Drawings hidden in the notes show again; whether they were hidden.
    @discardableResult
    func showDrawings() -> Bool {
        guard let marks = score?.marksModel, marks.hiddenLayers.contains("ink") else { return false }
        marks.showLayers(["ink"], true)
        return true
    }

    /// The eraser moved (InkInput, BUG-05): its points go to the pen in the page's pixels, with how far round them its ring
    /// reaches there, which is what it takes, zoomed in or not (PenModel.rub). A dot that closed the palette took nothing.
    func rubbed(_ points: [CGPoint], lifted: Bool) {
        if showDrawings() { onlyShows = true }
        defer { if lifted { onlyShows = false } }
        guard !onlyShows, let score else { return }
        if lifted, palette.onlyClosed(score.ink.stroke.samples) { return score.ink.unrubbed() }
        let web = score.webView
        score.penModel.rub(points.map(web.pagePoint), reach: PolkaBehavior.eraserSize / 2 / web.shownZoom, lifted: lifted, in: score.piece?.id)
    }

    /// How the stroke beginning now looks while it is written, at the page's zoom and in its colours (PenModel.liveStyle).
    private var liveStyle: LiveInkView.Style? {
        guard let score else { return nil }
        let web = score.webView
        return score.penModel.liveStyle(zoom: web.scrollView.zoomScale, staffSpace: score.staffSpace, origin: web.scrollView.convert(CGPoint.zero, to: web))
    }
}

/// What the pen asks of the score of its steps (`PenScore`).
extension ScoreController {
    func inkIds() async -> Set<String> {
        guard let piece else { return [] }
        let marks = facadeObject(await MusicCore.run { PieceCore(piece: piece.id).send(.marks) })
        return Set((marks?["ink"] as? [[String: Any]] ?? []).compactMap { $0["id"] as? String })
    }

    func showStep(at tick: Double) async {
        await stylus.showStep(at: tick)
    }
}
