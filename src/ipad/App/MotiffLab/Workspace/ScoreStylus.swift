import Combine
import UIKit
import WebKit

/// The stylus on the notes (kit «Полка»: canvas ST-01; design/polka/behavior.ru.md, 4.11.9). It points as a
/// finger does until the pencil is on, or always writes with «Стилус сразу пишет»: wherever the notes are open for writing, the panels
/// shown or away (who writes: InputRules). A type of its own that the controller holds (`ScoreController.stylus`): it decides whether the notes are open
/// for writing (`opens`, the one writer of `PenModel.penOn`, which who takes a touch follows: InputRules), hands what was
/// written to the pen in the page's pixels, tells a dot from a press of a sign, knows what the hand did just before (`hand`),
/// takes back and does again what the pen did, by the buttons over the pencil's sign, the iPad's gestures and the
/// keyboard, for as long as the piece is open, and changes the tool by the palette at its tip (`palette`). What it does as on a PDF's
/// pages is SheetStylus's.
@MainActor
final class ScoreStylus: SheetStylus {
    let hand = StylusHand()
    let side = StylusSide()
    let panel = PencilPanel()
    /// What the hand's touches chose on the notes, asked of every event of the page first.
    private(set) lazy var palm = PalmTouches(hand: hand)
    /// An edge of the place or a label's word led by it.
    let lead = StylusLead()
    /// The rings at the place's edges, which it moves them by.
    let rings = PlaceRings()
    let palette = StylusPalette()
    let hint = StylusHint()
    /// Something of the piece's stands over the notes in their place (PolkaPlacesBeside); told by the piece's screen.
    var notesAway = false {
        didSet { look() }
    }
    var tells = StylusTells()
    /// The stroke being written, for «О приложении».
    private var writing: LastStroke?
    /// The score written on; set once, by the controller that holds this.
    private weak var score: ScoreController?
    private var following: Set<AnyCancellable> = []
    /// The press of the eraser now began where the drawings were hidden: it shows them and takes nothing it could not show.
    private var onlyShows = false

    var pen: (any PenHolder)? { score?.penModel }
    var ink: InkInput? { score?.ink }
    var leading: Bool { lead.what != nil }

    /// Follows the score: its pen's strokes, and all that opens and closes the notes for writing. Once, as the score is made.
    func follow(_ score: ScoreController) {
        self.score = score
        palm.score = score
        palm.follow(score.webView.scrollView)
        lead.follow(score)
        rings.follow(score)
        palette.follow(self)
        palette.follow(score.webView.scrollView)
        palette.unchoose = { [weak score] in Task { await score?.showSelection() } }
        palette.note = { [weak self] tip in Task { await self?.note(at: tip) } }
        if !StylusHand.used { score.penModel.pen.writeOnChoosing() }
        score.penModel.steps.stepped = { [weak self] in self?.stepped($0, $1) }
        score.ink.pencil.perform = { [weak self] in self?.gestured($0, at: $1) }
        score.$pages.removeDuplicates().dropFirst().sink { [weak self] _ in self?.palette.pageTurned() }.store(in: &following)
        let ink = score.ink
        ink.style = { [weak self] point in self.flatMap { $0.taken(point) ? nil : $0.liveStyle } }
        ink.ended = { [weak self] samples in self?.wrote(samples) }
        ink.rubs = { [weak self] in self?.rubs ?? false }
        ink.rubbed = { [weak self] in self?.rubbed($0, reach: $1, lifted: $2, press: $3) }
        ink.unrubbed = { [weak self, weak score] in
            self?.onlyShows = false
            score?.penModel.leaveRub(in: score?.piece?.id)
        }
        ink.hover.look = { [weak self] in self?.hovers(at: $0) }
        ink.penDown = { [weak self] in self?.pressed($0, byPencil: $1) }
        score.penModel.$pen.dropFirst().sink { [weak self] _ in self?.panel.used() }.store(in: &following)
        // Read on the next turn of the main queue, once the change each tells of is made.
        StylusAtOnce.shared.$on.dropFirst().receive(on: DispatchQueue.main).sink { [weak self] _ in self?.applyInput() }.store(in: &following)
        score.fingering.model.$digits.map { _ in }.merge(with: score.selectionModel.$phraseSteps.map { _ in }).dropFirst(2)
            .receive(on: DispatchQueue.main).sink { [weak self] in self?.panel.used() }.store(in: &following)
        Publishers.MergeMany(
            score.$shown.map { _ in }.eraseToAnyPublisher(), score.keyModel.objectWillChange.map { _ in }.eraseToAnyPublisher(),
            score.phraseSigns.$tool.map { _ in }.eraseToAnyPublisher(),
            score.fingering.model.$taking.map { _ in }.eraseToAnyPublisher(), score.labelSigns.$moving.map { _ in }.eraseToAnyPublisher()
        )
        .receive(on: DispatchQueue.main).sink { [weak self] _ in self?.look() }.store(in: &following)
    }

    /// Whether the notes are open for writing. Not while they are covered, or something stands in their place, or
    /// read at sight; not on a piece opened only to read, nor on notes that are not the written ones (a draft, another source's, another key); nor while the app waits
    /// for a place to be shown (a phrase's boundary, a note for a digit of the fingers' tool, a label's new bar). There the stylus does what a finger does.
    var opens: Bool {
        guard let score, score.shown, let piece = score.piece, !piece.readOnly, !piece.shownOnly, piece.draft == nil else { return false }
        return score.penRefusal == nil && !notesAway && !score.covered && !score.concertWanted && !score.phraseSigns.tool
            && score.fingering.model.taking != .tool && score.labelSigns.moving == nil
    }

    /// Whether an event of the page is the stylus' or its hand's, and nothing more is to be done with it: an edge touched, which
    /// brings the rings, though not under a resting palm; and what the palm did.
    func takes(_ event: PageEvent) -> Bool {
        if !hand.rests, palette.takes(event) { return true }
        guard case .edgeTouched = event else {
            if palm.takes(event) { return true }
            // «Место» is for one movement: after it the stylus does what it did.
            if case .chosen = event, score?.penModel.pen.placing == true { score?.penModel.pen.endPlacing() }
            return false
        }
        if !hand.rests || lead.what != nil { rings.come() }
        return true
    }

    /// The sound starts: the rings go.
    func soundStarts() { rings.go() }

    func applyInput() { score?.applyInput() }

    /// Looks again whether the notes are open for writing (`opens`), and turns the pen on or off as they are.
    func look() {
        guard let score else { return }
        // The panel's tool waits for nothing: notes that open again are the stylus's.
        if !opens {
            score.penModel.stopDrawing()
            panel.sheetChanged()
        }
        guard score.penModel.penOn != opens else { return }
        // What was chosen on the piece's PDF meanwhile; the fill just taken from the phrases' or the fingers' tool is not kept there.
        if opens {
            let was = score.penModel.pen
            score.penModel.pen = PenMemory.saved()
            if let filling = was.filling { score.penModel.pen.fill(filling) }
            if was.fillLasts { score.penModel.pen.take(.fill) }
        }
        score.penModel.penOn = opens
        if !opens {
            palette.close()
            score.penModel.pen.endFill()
        }
        if opens, let own = score.piece?.own?.id { score.penModel.open(InkJournal(piece: own)) }
    }

    /// The step of the pen's at `tick` is about to go or to come back: the sheet goes there first where it is out of view, and
    /// stands long enough for the musician to see what does.
    func showStep(at tick: Double) async {
        guard let score, let went = try? await score.scorePage.call(.showStep, ["start": tick]), went as? Bool != false else { return }
        if let bar = went as? [String: Double], let x = bar["x"], let y = bar["y"] { centre(CGPoint(x: x, y: y), in: score.webView.scrollView) }
        palette.sheetGoes()
        try? await Task.sleep(for: .seconds(PolkaStylusMeasure.backGoes))
    }

    /// Zoomed in, only the scroll view moves the sheet: a point in the page's pixels to its middle, as near as it goes.
    private func centre(_ point: CGPoint, in sheet: UIScrollView) {
        let size = sheet.bounds.size, zoom = sheet.zoomScale
        sheet.scrollRectToVisible(CGRect(x: point.x * zoom - size.width / 2, y: point.y * zoom - size.height / 2, width: size.width, height: size.height),
                                  animated: true)
    }

    /// «Заметка» of the palette: a note over the bar under the tip, a point of the web view, else over the one in its middle.
    func note(at tip: CGPoint?) async {
        guard let score, score.shown, let piece = score.piece?.id else { return }
        let web = score.webView
        let at = web.pagePoint(tip ?? CGPoint(x: web.bounds.midX, y: web.bounds.midY))
        guard let bar = (try? await score.scorePage.call(.barAt, at)) as? [String: Double], let start = bar["start"], let end = bar["end"],
              score.piece?.id == piece else { return }
        score.startNote(over: start..<end)
    }

    // MARK: - What the stylus does on the sheet

    /// The stylus came to the sheet (`down`) or left it: the page stands and hears no hand meanwhile (#521 10; page-sounding.ts
    /// `writing`), and what the hand did just before is put back.
    private func pressed(_ down: Bool, byPencil: Bool) {
        if down, let gesture = score?.ink.stroke, came(gesture, byPencil: byPencil) {
            if let point = gesture.samples.first?.point, !lead.takes(point) { rings.go() }
            if score?.penModel.tool != .eraser {
                writing = LastStroke()
                writing?.came(to: .began)
            }
        } else if !down {
            hand.stylus(down: false)
            panel.used()
            // Not handed over (`wrote`) before the stylus was gone.
            writing?.came(to: .letGo)
            writing = nil
        }
        guard let score, score.shown else { return }
        Task { await score.scorePage.send(.writing, ["on": down]) }
    }

    /// Whether a stroke that began at `point` is none: it leads something, or its touch opened the palette.
    private func taken(_ point: CGPoint) -> Bool {
        palette.took || lead.takes(point, byPencil: score?.ink.stroke.byPencil ?? true)
    }

    /// Whether the stroke beginning now rubs out: the eraser is in hand and leads no edge.
    private var rubs: Bool {
        guard let score, score.penModel.tool == .eraser else { return false }
        return !(score.ink.stroke.samples.first.map { taken($0.point) } ?? false)
    }

    /// What the stylus over the glass would do at `point`: nothing to show where it does not write or while the palette is open.
    private func hovers(at point: CGPoint) -> InkHover.Look? {
        guard let score, score.penModel.writers.contains(.stylus), !score.ink.down, palette.open == nil, !lead.takes(point) else { return nil }
        return score.penModel.tool == .eraser ? .eraser : liveStyle.map(InkHover.Look.stroke)
    }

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
            if step.isLost { self?.tells.lost() }
        }
        guard let score, let piece = score.piece, score.shown, !samples.isEmpty else { return ended(.noBar) }
        let points: [[String: Double]] = samples.map { sample in
            var point = score.webView.pagePoint(sample.point)
            point["pressure"] = sample.pressure
            return point
        }
        let dot = InkSample.isDot(samples, within: PolkaStylusMeasure.stroke) ? points.first : nil
        if palette.onlyClosed(samples) { return ended(.sign) }
        let byPencil = score.ink.stroke.byPencil
        score.penModel.keep(points, in: piece.id, unless: { [self, weak score] in
            if let dot, let page = score?.scorePage {
                if (try? await page.call(.pressSign, dot)) as? Bool == true { return true }
                if await takesAway(dot, byPencil: byPencil) { return true }
            }
            self.showDrawings()
            return false
        }, then: ended)
    }

    /// Whether a dot at a point of the page took the panels away instead of staying (`PencilPanel`): the stylus's on the empty paper, a
    /// finger's anywhere.
    func takesAway(_ dot: [String: Double], byPencil: Bool) async -> Bool {
        guard panel.stands else { return false }
        if byPencil, (try? await score?.scorePage.call(.onPaper, dot)) as? Bool != true { return false }
        panel.paperTouched()
        return true
    }

    /// Drawings hidden in the notes show again; whether they were hidden.
    @discardableResult
    func showDrawings() -> Bool {
        guard let marks = score?.marksModel, marks.hiddenLayers.contains("ink") else { return false }
        marks.showLayers(["ink"], true)
        return true
    }

    /// The eraser moved (InkInput, BUG-05): its points go to the pen in the page's pixels, with how far round them its ring
    /// reaches there (`reach` on the screen), which is what it takes, zoomed in or not (PenModel.rub). A dot that closed the palette
    /// took nothing, nor does one that took the panels away.
    func rubbed(_ points: [CGPoint], reach: CGFloat, lifted: Bool, press: [InkSample] = []) {
        if showDrawings() { onlyShows = true }
        defer { if lifted { onlyShows = false } }
        guard !onlyShows, let score else { return }
        if lifted, palette.onlyClosed(press) { return score.ink.unrubbed() }
        let web = score.webView
        let rubs: @MainActor () -> Void = { [weak score, piece = score.piece?.id] in
            score?.penModel.rub(points.map(web.pagePoint), reach: reach / web.shownZoom, lifted: lifted, in: piece)
        }
        if lifted, panel.stands, InkSample.isDot(press, within: PolkaStylusMeasure.stroke), let point = press.first?.point {
            let (dot, byPencil) = (web.pagePoint(point), score.ink.stroke.byPencil)
            Task { await takesAway(dot, byPencil: byPencil) ? score.ink.unrubbed() : rubs() }
        } else {
            rubs()
        }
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
