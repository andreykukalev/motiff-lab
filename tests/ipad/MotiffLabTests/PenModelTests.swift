import XCTest

@testable import MotiffLab

/// PenModel (S6, ADR 0031 section 3) against a fake score: a stroke is anchored on the page and kept through music-core as
/// one step of the Pen's history, Undo and Redo take it back and do it again, a press of the eraser is sent as it moves and
/// saved as one step when it lifts, and the Pen turned on or off goes to the score. What ScoreController did before the
/// move, call for call. Since finding 31 (v0.10) the colour bars colour through the score and the eraser takes the colour;
/// since v1.4 (i-5) each is a step of the same history, which Undo sends back reversed and Redo as it was.
@MainActor
final class PenModelTests: XCTestCase {
    /// The score as the pen sees it: a page that answers `anchor` and `rubEnd`, and the changes asked of the marks.
    @MainActor
    private final class FakeScore: PenScore {
        @MainActor
        final class Page: ScorePage {
            var anchored: [String: Any] = ["id": "s1", "tool": "pen"]
            var rubbed: [String: Any] = [:]
            private(set) var commands: [PageCommand] = []
            private(set) var rubPoints: [[[String: Double]]] = []

            func run(_ command: PageCommand, _ argument: Any?) async throws -> Any? {
                commands.append(command)
                switch command {
                case .anchor: return anchored
                case .rubEnd: return rubbed
                case .rub:
                    rubPoints.append((argument as? [String: Any])?["points"] as? [[String: Double]] ?? [])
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
        /// Whether each colour the eraser took was to be drawn at once.
        private(set) var uncolourDraws: [Bool] = []
        /// What the colour bars changed, as the score answers it: nothing when it is empty, else the span laid in its colour.
        var colourChanges = true
        var changed: (() -> Void)?

        func changeMarks(_ piece: Int32, _ call: PieceCore.Call, _ request: [String: Any], draws: Bool) async {
            changes.append(Change(piece: piece, call: call.rawValue, request: facadeRequest(request), draws: draws))
            changed?()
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

        func uncolourBars(_ spans: [Range<Double>], draws: Bool) async -> Recolouring {
            coloured.append("off " + spans.map { "\(Int($0.lowerBound))-\(Int($0.upperBound))" }.joined(separator: " "))
            uncolourDraws.append(draws)
            changed?()
            return Recolouring(taken: spans.map { Recolouring.Highlight(onset: $0.lowerBound, end: $0.upperBound, colour: "amber") })
        }

        func recolour(_ change: Recolouring, draws: Bool) async {
            if !change.isEmpty {
                recoloured.append(change)
                recolourDraws.append(draws)
            }
            changed?()
        }

        /// The changes of the player's fingers made, undone and redone (v1.10), and the fingers as they leave the marks.
        private(set) var fingered: [FingerChange] = []
        var ownFingers: [String: Int] = [:]

        func changeFingers(_ change: FingerChange) async {
            fingered.append(change)
            for note in change.notes { ownFingers[note] = change.after[note] }
            changed?()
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

    func off_testAStrokeIsAnchoredOnThePageAndKeptAsOneStep() async {
        let (model, score) = made()
        let dropped = expectation(description: "the live stroke dropped")
        model.keep(points, in: 7) { dropped.fulfill() }
        await fulfillment(of: [dropped], timeout: 5)
        XCTAssertEqual(score.page.commands, [.anchor])
        XCTAssertEqual(score.changes, [FakeScore.Change(piece: 7, call: "ink.add", request: facadeRequest(["strokes": [score.page.anchored]]), draws: true)])
        XCTAssertTrue(model.canUndo)
        XCTAssertFalse(model.canRedo)
    }

    func off_testUndoTakesTheStrokeAwayAndRedoBringsItBack() async {
        let (model, score) = made()
        model.keep(points, in: 7) {}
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

    /// The fingers set through the Pen's queue, the change `then` gets once it is set.
    private func setFingers(_ wanted: FingerChange, on model: PenModel) async -> FingerChange {
        let done = expectation(description: "set")
        var change = FingerChange()
        model.setFingers(wanted) {
            change = $0 ?? FingerChange()
            done.fulfill()
        }
        await fulfillment(of: [done], timeout: 5)
        return change
    }

    /// A digit set with the pad or a suggestion kept (v1.10) is one step of the Pen's history: Undo puts the fingers back as
    /// they were (none where there was none), Redo sets them again; a change that changes nothing is no step.
    func off_testUndoPutsTheFingersBackAndRedoSetsThemAgain() async {
        let (model, score) = made()
        score.ownFingers = ["n_2": 2, "n_3": 4, "n_9": 5]
        let change = FingerChange(setting: ["n_1": 3, "n_2": 1, "n_3": nil], from: ["n_2": 2, "n_3": 4, "n_9": 5])
        XCTAssertEqual(change.removed, ["n_3"])
        XCTAssertEqual(change.set, [FingerPick(noteId: "n_1", finger: 3), FingerPick(noteId: "n_2", finger: 1)])
        let same = expectation(description: "nothing to change")
        model.setFingers(FingerChange(setting: ["n_9": 5], from: [:])) {
            XCTAssertNil($0, "the same finger is no change: nil, so the score still tells its page")
            same.fulfill()
        }
        let result = await setFingers(change, on: model)
        await fulfillment(of: [same], timeout: 5)
        XCTAssertEqual(result, change)
        XCTAssertEqual(score.fingered, [change])
        let undone = expectation(description: "undone")
        score.changed = { if score.fingered.count == 2 { undone.fulfill() } }
        model.undo()
        await fulfillment(of: [undone], timeout: 5)
        XCTAssertEqual(score.fingered[1].set, [FingerPick(noteId: "n_2", finger: 2), FingerPick(noteId: "n_3", finger: 4)])
        XCTAssertEqual(score.fingered[1].removed, ["n_1"], "n_1 had no finger before")
        XCTAssertFalse(model.canUndo, "the change that changed nothing was no step")
        let redone = expectation(description: "redone")
        score.changed = { if score.fingered.count == 3 { redone.fulfill() } }
        model.redo()
        await fulfillment(of: [redone], timeout: 5)
        XCTAssertEqual(score.fingered[2], change)
        XCTAssertEqual(score.changes, [], "no call of the ink")
    }

    /// Two picks on the pad in quick succession: each is made in the queue against the fingers the one before left, not
    /// those of the tap, so Undo takes them back one at a time (E-fingering-9).
    func off_testQuickChangesOfTheFingersAreMadeAgainstWhatTheOneBeforeLeft() async {
        let (model, score) = made()
        let tapped: [String: Int] = [:]
        model.setFingers(FingerChange(setting: ["n_1": 3], from: tapped)) { _ in }
        let second = await setFingers(FingerChange(setting: ["n_1": 4], from: tapped), on: model)
        XCTAssertEqual(second.before, ["n_1": 3], "made against the first change, not the fingers at the tap")
        XCTAssertEqual(score.ownFingers, ["n_1": 4])
        let undone = expectation(description: "undone")
        score.changed = { if score.fingered.count == 3 { undone.fulfill() } }
        model.undo()
        await fulfillment(of: [undone], timeout: 5)
        XCTAssertEqual(score.ownFingers, ["n_1": 3], "one step back: the first pick's finger")
        XCTAssertTrue(model.canUndo)
    }

    /// The toast's «Отменить» after «Оставить» takes back that change while it is the Pen's last step, and nothing once
    /// another step came after it.
    func off_testTheKeptFingersAreUndoneOnlyWhileTheyAreTheLastStep() async {
        let (model, score) = made()
        let kept = await setFingers(FingerChange(setting: ["n_1": 3], from: [:]), on: model)
        let later = await setFingers(FingerChange(setting: ["n_2": 4], from: [:]), on: model)
        model.undo(fingers: kept)
        let undone = expectation(description: "undone")
        score.changed = { if score.fingered.count == 3 { undone.fulfill() } }
        model.undo(fingers: later)
        await fulfillment(of: [undone], timeout: 5)
        XCTAssertEqual(score.fingered.last, later.reversed, "the first call took nothing back: it was not the last step")
        XCTAssertEqual(score.ownFingers, ["n_1": 3])
        XCTAssertTrue(model.canUndo, "the kept change is still a step")
    }

    func off_testAStrokeWrittenWithTheEraserIsNotKept() async {
        let (model, score) = made()
        model.pen.choose(.eraser)
        let dropped = expectation(description: "the live stroke dropped")
        model.keep(points, in: 7) { dropped.fulfill() }
        await fulfillment(of: [dropped], timeout: 5)
        XCTAssertEqual(score.page.commands, [], "the eraser rubs out as it moves")
        XCTAssertEqual(score.changes, [])
        XCTAssertFalse(model.canUndo)
    }

    func off_testAPressOfTheEraserIsSentAsItMovesAndSavedAsOneStepWhenItLifts() async {
        let (model, score) = made()
        score.page.rubbed = ["removed": [["id": "a"]], "added": [["id": "b"]]]
        model.rub([["x": 1, "y": 2]], lifted: false, in: 7)
        model.rub([["x": 3, "y": 4]], lifted: true, in: 7)
        await changes(score, 2)
        XCTAssertEqual(score.page.commands, [.rub, .rubEnd])
        XCTAssertEqual(score.page.rubPoints, [[["x": 1, "y": 2], ["x": 3, "y": 4]]], "points that come while a send waits go with it")
        XCTAssertEqual(score.changes, [
            FakeScore.Change(piece: 7, call: "ink.add", request: facadeRequest(["strokes": [["id": "b"]]]), draws: false),
            FakeScore.Change(piece: 7, call: "ink.remove", request: facadeRequest(["ids": ["a"]]), draws: true),
        ], "the pieces left, then the marks cut, drawn once both are done")
        XCTAssertTrue(model.canUndo)
    }

    func off_testTheColourBarsColourInTheirColourAndOnlyWhileTheyAreTheTool() async {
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
    func off_testUndoAndRedoTakeBackAndDoAgainWhatTheColourBarsColoured() async {
        let (model, score) = made()
        model.keep(points, in: 7) {}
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

    func off_testAColouringThatChangedNothingIsNoStep() async {
        let (model, score) = made()
        score.colourChanges = false
        model.pen.choose(.colour)
        model.colour(0, 1920)
        await coloured(score, 1)
        let settled = expectation(description: "the queue's turn is over")
        model.keep(points, in: 7) { settled.fulfill() }
        await fulfillment(of: [settled], timeout: 5)
        XCTAssertFalse(model.canUndo, "nothing to take back: nothing was coloured, and a stroke written with the colour bars is not kept")
    }

    func off_testTheScoreHearsWhenTheColourBarsComeOrGoOrChangeColour() {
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

    func off_testTheEraserTakesTheColourItPassedOverWhenItLifts() async {
        let (model, score) = made()
        score.page.rubbed = ["uncoloured": [["start": 240, "end": 360], ["start": 480, "end": 480], ["start": 600, "end": 720]]]
        model.rub([["x": 1, "y": 2]], lifted: true, in: 7)
        await coloured(score, 1)
        XCTAssertEqual(score.coloured, ["off 240-360 600-720"], "a stretch of no length is left out")
        XCTAssertEqual(score.changes, [], "no ink was cut")
        XCTAssertEqual(score.uncolourDraws, [true], "with no ink cut, the colour taken draws its own answer")
        XCTAssertTrue(model.canUndo, "the colour it took is a step (v1.4 i-5)")
    }

    /// r-1: the press itself is drawn once, as its Undo and Redo are: the colour it took first, not drawn, then the ink,
    /// whose last call draws both (it drew twice: the stroke cut, then the colour).
    func off_testAPressThatCutInkAndTookAColourIsDrawnOnce() async {
        let (model, score) = made()
        score.page.rubbed = ["removed": [["id": "a"]], "added": [["id": "b"]], "uncoloured": [["start": 0, "end": 480]]]
        model.rub([["x": 1, "y": 2]], lifted: true, in: 7)
        await changes(score, 2)
        XCTAssertEqual(score.coloured, ["off 0-480"], "the colour went first")
        XCTAssertEqual(score.uncolourDraws, [false], "and waited for the ink")
        XCTAssertEqual(score.changes.map(\.call), ["ink.add", "ink.remove"])
        XCTAssertEqual(score.changes.map(\.draws), [false, true], "the ink's last call draws the press once")
        XCTAssertTrue(model.canUndo)
    }

    /// A press of the eraser that cut a stroke and took a colour is one step: Undo puts back both, Redo takes both again,
    /// each drawn once, by the step's last ink call after the colours.
    func off_testAPressThatCutInkAndTookAColourIsOneStep() async {
        let (model, score) = made()
        score.page.rubbed = ["removed": [["id": "a"]], "uncoloured": [["start": 0, "end": 480]]]
        model.rub([["x": 1, "y": 2]], lifted: true, in: 7)
        await changes(score, 1) // the ink goes last, after the colour (r-1)
        let taken = Recolouring(taken: [Recolouring.Highlight(onset: 0, end: 480, colour: "amber")])
        model.undo()
        await changes(score, 2)
        XCTAssertEqual(score.changes.map(\.call), ["ink.remove", "ink.add"], "the stroke cut comes back")
        XCTAssertEqual(score.recoloured, [taken.reversed], "and the colour, in the same Undo")
        XCTAssertEqual(score.recolourDraws, [false], "the colours wait for the ink")
        XCTAssertEqual(score.changes[1].draws, true, "the ink's last call draws the step once")
        XCTAssertFalse(model.canUndo, "one step")
        model.redo()
        await changes(score, 3)
        XCTAssertEqual(score.changes.map(\.call), ["ink.remove", "ink.add", "ink.remove"])
        XCTAssertEqual(score.recoloured, [taken.reversed, taken])
        XCTAssertEqual(score.recolourDraws, [false, false])
        XCTAssertEqual(score.changes[2].draws, true, "drawn once again")
    }

    func off_testThePenTurnedOnOrOffGoesToTheScore() {
        let (model, score) = made()
        model.penOn = true
        model.penOn = false
        XCTAssertEqual(score.turned, [true, false])
    }
}
