import XCTest

@testable import MotiffLab

/// PenModel (S6, ADR 0031 section 3) against a fake score: a stroke is anchored on the page and kept through music-core as
/// one step of the Pen's history, Undo and Redo take it back and do it again, a press of the eraser is sent as it moves and
/// saved as one step when it lifts, and the stylus writing or not goes to the score. Since finding 31 (v0.10) the colour bars
/// colour through the score, since v1.4 (i-5) as a step of the same history, which Undo sends back reversed and Redo as it was.
@MainActor
final class PenModelTests: XCTestCase {
    /// The score as the pen sees it: a page that answers `anchor` and `rubEnd`, and the changes asked of the marks.
    @MainActor
    private final class FakeScore: PenScore {
        @MainActor
        final class Page: ScorePage {
            var anchored: [String: Any] = ["id": "s1", "tool": "pen"]
            var rubbed: [String: Any] = [:]
            /// The mark kept is to be seen.
            var shows = false
            private(set) var commands: [PageCommand] = []
            private(set) var rubPoints: [[[String: Double]]] = []
            private(set) var rubReaches: [Double] = []

            func run(_ command: PageCommand, _ argument: Any?) async throws -> Any? {
                commands.append(command)
                switch command {
                case .anchor: return anchored
                case .rubEnd: return rubbed
                case .strokeShown: return shows
                case .rub:
                    rubPoints.append((argument as? [String: Any])?["points"] as? [[String: Double]] ?? [])
                    rubReaches.append((argument as? [String: Any])?["reach"] as? Double ?? 0)
                    return nil
                default: return nil
                }
            }

            func post(_ command: PageCommand, _ argument: Any) {
                commands.append(command)
            }
        }

        struct Change: Equatable {
            var piece: Int32
            var call: String
            var request: String
            var draws: Bool
        }

        let page = Page()
        var scorePage: ScorePage { page }
        var pieceId: Int32? = 7
        private(set) var changes: [Change] = []
        private(set) var turned: [Bool] = []
        private(set) var colouringChanges = 0
        private(set) var coloured: [String] = []
        /// The changes Undo and Redo sent back, and whether each was to be drawn.
        private(set) var recoloured: [Recolouring] = []
        private(set) var recolourDraws: [Bool] = []
        /// What the colour bars changed, as the score answers it: nothing when it is empty, else the span laid in its colour.
        var colourChanges = true
        var changed: (() -> Void)?
        /// Whether music-core takes what is sent.
        var takes = true

        func changeMarks(_ piece: Int32, _ call: PieceCore.Call, _ request: [String: Any], draws: Bool) async -> Bool {
            changes.append(Change(piece: piece, call: call.rawValue, request: facadeRequest(request), draws: draws))
            changed?()
            return takes
        }

        func penTurned(_ on: Bool) {
            turned.append(on)
        }

        func colouringChanged() {
            colouringChanges += 1
        }

        func colourBars(_ span: Range<Double>, in colour: String) async -> Recolouring {
            coloured.append("\(colour) \(Int(span.lowerBound))-\(Int(span.upperBound))")
            changed?()
            return colourChanges ? Recolouring(laid: [Recolouring.Highlight(onset: span.lowerBound, end: span.upperBound, colour: colour)]) : Recolouring()
        }

        func recolour(_ change: Recolouring, draws: Bool) async {
            if !change.isEmpty {
                recoloured.append(change)
                recolourDraws.append(draws)
            }
            changed?()
        }

        /// The piece's strokes, for a history kept from before.
        var ink: Set<String> = []
        /// Where the notes were asked to show a step, before it went or came back.
        private(set) var shownAt: [Double] = []

        func inkIds() async -> Set<String> { ink }

        func showStep(at tick: Double) async {
            shownAt.append(tick)
        }
    }

    private var kept: PenState?
    private let points: [[String: Double]] = [["x": 10, "y": 20, "pressure": 0.5], ["x": 30, "y": 40, "pressure": 0.6]]

    override func setUp() async throws {
        kept = PenMemory.saved()
    }

    override func tearDown() async throws {
        if let kept { PenMemory.keep(kept) }
    }

    private func made() -> (PenModel, FakeScore) {
        let model = PenModel()
        let score = FakeScore()
        model.score = score
        model.pen.choose(.pencil)
        return (model, score)
    }

    /// Waits until the score has been asked to colour or take the colour `count` times in all.
    private func coloured(_ score: FakeScore, _ count: Int) async {
        guard score.coloured.count < count else { return }
        let done = expectation(description: "\(count) colourings")
        done.assertForOverFulfill = false
        score.changed = { if score.coloured.count == count { done.fulfill() } }
        await fulfillment(of: [done], timeout: 5)
        score.changed = nil
    }

    /// Waits until Undo and Redo have sent `count` changes of the highlights back in all.
    private func recoloured(_ score: FakeScore, _ count: Int) async {
        guard score.recoloured.count < count else { return }
        let done = expectation(description: "\(count) changes sent back")
        done.assertForOverFulfill = false
        score.changed = { if score.recoloured.count == count { done.fulfill() } }
        await fulfillment(of: [done], timeout: 5)
        score.changed = nil
    }

    /// Waits until the score has been asked for `count` changes of the marks in all.
    private func changes(_ score: FakeScore, _ count: Int) async {
        guard score.changes.count < count else { return }
        let done = expectation(description: "\(count) changes")
        done.assertForOverFulfill = false
        score.changed = { if score.changes.count == count { done.fulfill() } }
        await fulfillment(of: [done], timeout: 5)
        score.changed = nil
    }

    func testAStrokeIsAnchoredOnThePageAndKeptAsOneStep() async {
        let (model, score) = made()
        let dropped = expectation(description: "the live stroke dropped")
        model.keep(points, in: 7) { _ in dropped.fulfill() }
        await fulfillment(of: [dropped], timeout: 5)
        XCTAssertEqual(score.page.commands, [.anchor, .strokeShown], "kept, and looked for on the page")
        XCTAssertEqual(score.changes, [FakeScore.Change(piece: 7, call: "ink.add", request: facadeRequest(["strokes": [score.page.anchored]]), draws: true)])
        XCTAssertTrue(model.canUndo)
        XCTAssertFalse(model.canRedo)
    }

    /// «О приложении» says how far the last stroke came, and one that is lost leaves no step to take back.
    func testAStrokeTellsHowFarItCame() async {
        let (model, score) = made()
        var came: [LastStroke.Step] = []
        func write(_ pressed: Bool = false) async {
            let ended = expectation(description: "the stroke ended")
            model.keep(points, in: 7, unless: { pressed }, then: {
                came.append($0)
                ended.fulfill()
            })
            await fulfillment(of: [ended], timeout: 5)
        }
        await write(true)
        score.takes = false
        await write()
        score.page.anchored = [:]
        await write()
        XCTAssertFalse(model.canUndo, "nothing was kept")
        (score.takes, score.page.anchored) = (true, ["id": "s1", "tool": "pen"])
        await write()
        XCTAssertTrue(model.canUndo)
        score.page.shows = true
        await write()
        model.pen.choose(.eraser)
        await write()
        XCTAssertEqual(came, [.sign, .refused, .noBar, .hidden, .shown, .noTool])
        XCTAssertEqual(LastStroke.Step.allCases.filter(\.isLost), [.noBar, .refused])
    }

    func testUndoTakesTheStrokeAwayAndRedoBringsItBack() async {
        let (model, score) = made()
        model.keep(points, in: 7) { _ in }
        model.undo()
        await changes(score, 2)
        XCTAssertEqual(score.changes[1], FakeScore.Change(piece: 7, call: "ink.remove", request: facadeRequest(["ids": ["s1"]]), draws: true))
        XCTAssertFalse(model.canUndo)
        XCTAssertTrue(model.canRedo)
        model.redo()
        await changes(score, 3)
        XCTAssertEqual(score.changes[2], FakeScore.Change(piece: 7, call: "ink.add", request: facadeRequest(["strokes": [score.page.anchored]]), draws: true))
        XCTAssertTrue(model.canUndo)
        XCTAssertFalse(model.canRedo)
    }

    /// The notes go to a step before it goes or comes back, and the page's margin is told of each once it is made.
    /// #1434: «назад» on the margin puts a label led to other bars back, and «вперёд» leads it again.
    func testALabelLedIsTakenBackAndLedAgain() async throws {
        let (model, score) = made()
        let was = try XCTUnwrap(PlaceLabelEntry(["onset": 240, "end": 1680, "name": "трель", "at": "2026-12-30T09:00:00Z"]))
        let now = try XCTUnwrap(PlaceLabelEntry(["onset": 3120, "end": 4560, "name": "трель", "at": "2026-12-30T09:00:00Z"]))
        var exchanged: [LabelStep] = []
        model.exchangeLabels = { exchanged.append($0) }
        model.keep(LabelStep(taken: [was], put: [now]))
        await model.keepLast()
        XCTAssertTrue(model.canUndo)
        model.undo()
        await model.keepLast()
        XCTAssertEqual(exchanged, [LabelStep(taken: [now], put: [was])])
        model.redo()
        await model.keepLast()
        XCTAssertEqual(exchanged.last, LabelStep(taken: [was], put: [now]))
        XCTAssertTrue(score.changes.isEmpty, "no stroke went or came")
    }

    func testAStepIsShownFirstAndTheMarginToldOfEach() async {
        let (model, score) = made()
        var told = 0
        model.stepped = { told += 1 }
        score.page.anchored = ["id": "s1", "bar": 1920]
        model.keep(points, in: 7) { _ in }
        model.undo()
        model.undo()
        await changes(score, 2)
        XCTAssertEqual(score.shownAt, [1920], "nothing is left for the second")
        model.redo()
        await changes(score, 3)
        XCTAssertEqual(score.shownAt, [1920, 1920])
        XCTAssertEqual(told, 3)
    }

    /// #1300: the steps go on after the app was closed with the piece open, and go when the musician leaves it.
    func testTheStepsGoOnFromTheDiskAndGoWithThePiece() async {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)/steps.jsonl")
        let (model, score) = made()
        model.open(InkJournal(piece: "p", file: file))
        model.keep(points, in: 7) { _ in }
        await changes(score, 1)
        let written = InkJournal(piece: "p", file: file)
        await written.settled()

        let (again, later) = made()
        later.ink = ["s1"]
        let journal = InkJournal(piece: "p", file: file)
        again.open(journal)
        again.undo()
        await changes(later, 1)
        XCTAssertEqual(later.changes.map(\.request), [facadeRequest(["ids": ["s1"]])])
        XCTAssertTrue(again.canRedo)
        let left = expectation(description: "left")
        again.close()
        again.keep(points, in: 7, unless: { true }, then: { _ in left.fulfill() })
        await fulfillment(of: [left], timeout: 5)
        XCTAssertFalse(again.canUndo || again.canRedo)
        await journal.settled()
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
    }

    func testTheStepsGoThoughThePiecesScreenGoesFirst() async {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)/steps.jsonl")
        let journal = InkJournal(piece: "p", file: file)
        let score = FakeScore()
        var model: PenModel? = PenModel()
        model?.score = score
        model?.pen.choose(.pencil)
        model?.open(journal)
        model?.keep(points, in: 7) { _ in }
        await changes(score, 1)
        await journal.settled()
        XCTAssertTrue(FileManager.default.fileExists(atPath: file.path))
        model?.close()
        model = nil
        await until(5) { !FileManager.default.fileExists(atPath: file.path) }
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
    }

    func testAStrokeWrittenWithTheEraserIsNotKept() async {
        let (model, score) = made()
        model.pen.choose(.eraser)
        let dropped = expectation(description: "the live stroke dropped")
        model.keep(points, in: 7) { _ in dropped.fulfill() }
        await fulfillment(of: [dropped], timeout: 5)
        XCTAssertEqual(score.page.commands, [], "the eraser rubs out as it moves")
        XCTAssertEqual(score.changes, [])
        XCTAssertFalse(model.canUndo)
    }

    func testAPressOfTheEraserIsSentAsItMovesAndSavedAsOneStepWhenItLifts() async {
        let (model, score) = made()
        score.page.rubbed = ["removed": [["id": "a"]], "added": [["id": "b"]]]
        model.rub([["x": 1, "y": 2]], reach: 5.5, lifted: false, in: 7)
        model.rub([["x": 3, "y": 4]], reach: 5.5, lifted: true, in: 7)
        await changes(score, 2)
        XCTAssertEqual(score.page.commands, [.rub, .rubEnd])
        XCTAssertEqual(score.page.rubPoints, [[["x": 1, "y": 2], ["x": 3, "y": 4]]], "points that come while a send waits go with it")
        XCTAssertEqual(score.page.rubReaches, [5.5], "as far round as the ring shows")
        XCTAssertEqual(score.changes, [
            FakeScore.Change(piece: 7, call: "ink.add", request: facadeRequest(["strokes": [["id": "b"]]]), draws: false),
            FakeScore.Change(piece: 7, call: "ink.remove", request: facadeRequest(["ids": ["a"]]), draws: true),
        ], "the pieces left, then the marks cut, drawn once both are done")
        XCTAssertTrue(model.canUndo)
    }

    /// A press that begins while the one before still waits for the page is a press of its own (#1398).
    func testNothingGoesBetweenTwoPressesOfTheEraser() async {
        let (model, score) = made()
        score.page.rubbed = ["removed": [["id": "a"]], "added": [["id": "b"]]]
        model.rub([["x": 1, "y": 2]], reach: 5.5, lifted: true, in: 7)
        model.rub([["x": 300, "y": 2]], reach: 5.5, lifted: true, in: 7)
        await changes(score, 4)
        XCTAssertEqual(score.page.commands, [.rub, .rubEnd, .rub, .rubEnd])
        XCTAssertEqual(score.page.rubPoints, [[["x": 1, "y": 2]], [["x": 300, "y": 2]]])
    }

    /// Pieces that cannot be kept take no mark with them (#1398), and marks not taken away are no step (E-later-3).
    func testPiecesNotTakenLeaveTheMarkTheEraserCut() async {
        let (model, score) = made()
        (score.page.rubbed, score.takes) = (["removed": [["id": "a"]], "added": [["id": "b"]]], false)
        model.rub([["x": 1, "y": 2]], reach: 5.5, lifted: true, in: 7)
        await changes(score, 2)
        XCTAssertEqual(score.changes.last, FakeScore.Change(piece: 7, call: "ink.remove", request: facadeRequest(["ids": [String]()]), draws: true), "drawn as it was")
        score.page.rubbed["added"] = [[String: Any]]()
        model.rub([["x": 1, "y": 2]], reach: 5.5, lifted: true, in: 7)
        await model.keepLast()
        XCTAssertFalse(model.canUndo)
    }

    func testTheColourBarsColourInTheirColourAndOnlyWhileTheyAreTheTool() async {
        let (model, score) = made()
        model.colour(0, 1920)
        model.pen.choose(.colour)
        model.pen.setBarColour(.forest)
        model.colour(480, 960)
        model.colour(960, 960)
        await coloured(score, 1)
        XCTAssertEqual(score.coloured, ["forest 480-960"], "nothing with the pencil, nor for a passage of no length")
        XCTAssertEqual(score.changes, [], "the score keeps the highlights, the pen writes no stroke")
        XCTAssertTrue(model.canUndo, "a step of the Pen's history (v1.4 i-5)")
    }

    /// Answer 4 (a) of the plan of 1.4: the Pen's Undo and Redo take back and do again what the colour bars coloured, in
    /// the one history with the strokes, newest first, and its buttons follow.
    func testUndoAndRedoTakeBackAndDoAgainWhatTheColourBarsColoured() async {
        let (model, score) = made()
        model.keep(points, in: 7) { _ in }
        model.pen.choose(.colour)
        model.pen.setBarColour(.forest)
        model.colour(480, 960)
        await coloured(score, 1)
        let laid = Recolouring(laid: [Recolouring.Highlight(onset: 480, end: 960, colour: "forest")])
        model.undo()
        await recoloured(score, 1)
        XCTAssertEqual(score.recoloured, [laid.reversed], "the newest step first: the colour, not the stroke")
        XCTAssertEqual(score.recolourDraws, [true], "a step of colour alone draws its own answer")
        XCTAssertEqual(score.changes.count, 1, "the stroke is still there")
        XCTAssertTrue(model.canUndo)
        XCTAssertTrue(model.canRedo)
        model.redo()
        await recoloured(score, 2)
        XCTAssertEqual(score.recoloured, [laid.reversed, laid], "Redo colours it again")
        XCTAssertFalse(model.canRedo)
        model.undo()
        model.undo()
        await changes(score, 2)
        XCTAssertEqual(score.changes[1].call, "ink.remove", "then the stroke before it")
        XCTAssertFalse(model.canUndo)
        XCTAssertTrue(model.canRedo)
        model.redo()
        await changes(score, 3)
        model.colour(0, 480)
        await coloured(score, 2)
        XCTAssertFalse(model.canRedo, "a new colouring drops what Redo had")
    }

    func testAColouringThatChangedNothingIsNoStep() async {
        let (model, score) = made()
        score.colourChanges = false
        model.pen.choose(.colour)
        model.colour(0, 1920)
        await coloured(score, 1)
        let settled = expectation(description: "the queue's turn is over")
        model.keep(points, in: 7) { _ in settled.fulfill() }
        await fulfillment(of: [settled], timeout: 5)
        XCTAssertFalse(model.canUndo, "nothing to take back: nothing was coloured, and a stroke written with the colour bars is not kept")
    }

    func testTheScoreHearsWhenTheColourBarsComeOrGoOrChangeColour() {
        let (model, score) = made()
        let before = score.colouringChanges
        model.pen.setWidth(2)
        model.pen.setBarColour(.forest)
        XCTAssertEqual(score.colouringChanges, before, "the pencil's thickness, or a colour while the pencil writes, colours nothing")
        model.pen.choose(.colour)
        model.pen.setBarColour(.ochre)
        model.pen.choose(.eraser)
        XCTAssertEqual(score.colouringChanges, before + 3)
    }

    func testTheStylusWritingOrNotGoesToTheScore() {
        let (model, score) = made()
        model.penOn = true
        model.penOn = false
        XCTAssertEqual(score.turned, [true, false])
    }
}
