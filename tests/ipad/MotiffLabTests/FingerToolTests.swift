import XCTest

@testable import MotiffLab

/// The pencil's fingers' tool beyond a tap of a notehead (2.0 stage 3, the review of #1081): the capsule's «Отменить»
/// takes the last digit back, and VoiceOver's element «Нота» steps along the piece's notes, so a digit is set without
/// a touch of the sheet.
@MainActor
final class FingerToolTests: XCTestCase {
    private func change(_ note: String, _ finger: Int) -> FingerChange {
        FingerChange(setting: [note: finger], from: [:])
    }

    /// E-stylus-45: the panel closed, the stylus that writes at once goes on with the panel's fill; put away otherwise, it goes.
    func testThePanelsFillStaysInHandWithTheStylusThatWritesAtOnce() {
        let pen = PenModel()
        StylusAtOnce.shared.on = true
        defer { StylusAtOnce.shared.on = false }
        pen.draw(with: .fill)
        pen.stopDrawing()
        XCTAssertNil(pen.drawing)
        XCTAssertNotNil(pen.pen.filling)
        XCTAssertEqual(pen.pen.lasting, .fill, "what the sign opens with")
        StylusAtOnce.shared.on = false
        pen.draw(with: .fill)
        pen.stopDrawing()
        XCTAssertNil(pen.pen.filling)
    }

    /// «Отменить» has the tool's digits, the last one first; none are left once the tool is put away, and a digit
    /// set in «Пальцы» is not the tool's.
    func testTheCapsuleUndoTakesTheToolsLastDigitBack() {
        let model = FingeringModel()
        model.noteDigit(change("n1", 2))
        XCTAssertTrue(model.digits.isEmpty, "the tool is not on: no step of its own")
        model.take(tool: true)
        model.noteDigit(change("n1", 2))
        model.noteDigit(change("n2", 3))
        XCTAssertTrue(PolkaPencil.canUndo(.fingers, digits: model.digits.count, phraseSteps: false, strokes: false))
        XCTAssertEqual(model.undoneDigit(), change("n2", 3))
        XCTAssertEqual(model.undoneDigit(), change("n1", 2))
        XCTAssertNil(model.undoneDigit())
        XCTAssertFalse(PolkaPencil.canUndo(.fingers, digits: model.digits.count, phraseSteps: true, strokes: false), "the phrases' steps are the boundary tool's")
        XCTAssertTrue(PolkaPencil.canUndo(.boundary, digits: 0, phraseSteps: true, strokes: false))
        XCTAssertTrue(PolkaPencil.canUndo(.draw(.eraser), digits: 0, phraseSteps: false, strokes: true))
        XCTAssertFalse(PolkaPencil.canUndo(.draw(.pencil), digits: 1, phraseSteps: true, strokes: false), "a drawing tool takes back drawings alone")
        XCTAssertFalse(PolkaPencil.canRedo(.fingers, phraseSteps: true, strokes: true))
        model.noteDigit(change("n1", 2))
        model.take(tool: false)
        XCTAssertTrue(model.digits.isEmpty, "put away: the capsule's steps go with it")
    }

    /// «Нота» goes from note to note in the order they sound, a chord from its lowest note up; from no note it starts
    /// at the chosen place; at the piece's end and start it stays.
    func testTheNoteElementStepsAlongTheNotesInOrder() {
        let notes = FingerNotes([
            .init(id: "c", onset: 480, pitch: 64, name: "E4"), .init(id: "a", onset: 0, pitch: 60, name: "C4"),
            .init(id: "b", onset: 480, pitch: 55, name: "G3"), .init(id: "d", onset: 960, pitch: 62, name: "D4"),
        ])
        XCTAssertEqual(notes.notes.map(\.id), ["a", "b", "c", "d"])
        XCTAssertEqual(notes.step(from: nil, forward: true, at: 480)?.id, "b", "from the place's start")
        XCTAssertEqual(notes.step(from: nil, forward: false, at: 0)?.id, "a")
        XCTAssertEqual(notes.step(from: "b", forward: true, at: 0)?.id, "c")
        XCTAssertEqual(notes.step(from: "b", forward: false, at: 0)?.id, "a")
        XCTAssertNil(notes.step(from: "d", forward: true, at: 0))
        XCTAssertNil(notes.step(from: "a", forward: false, at: 0))
        XCTAssertEqual(notes.note("c")?.name, "E4")
    }

    /// Only a note that can take a digit is stepped to: with «Пальцы» open, the place's notes.
    func testTheNoteElementSkipsNotesThatTakeNoDigit() {
        let notes = FingerNotes([
            .init(id: "a", onset: 0, pitch: 60, name: "C4"), .init(id: "b", onset: 480, pitch: 62, name: "D4"),
            .init(id: "c", onset: 960, pitch: 64, name: "E4"),
        ])
        XCTAssertEqual(notes.step(from: "a", forward: true, at: 0) { $0.id != "b" }?.id, "c")
        XCTAssertEqual(notes.step(from: "c", forward: false, at: 0) { $0.id != "b" }?.id, "a")
        XCTAssertNil(notes.step(from: nil, forward: true, at: 0) { _ in false })
        let model = FingeringModel()
        XCTAssertFalse(model.canPick("a", ownEditable: true), "no tool: no note waits for a digit")
        model.take(tool: true)
        XCTAssertTrue(model.canPick("a", ownEditable: true))
        XCTAssertFalse(model.canPick("a", ownEditable: false), "in another key the musician's fingers are not set")
    }

    /// music-core's roll answer read: each note's id, onset, pitch and name.
    func testTheNotesAreReadFromMusicCoresRoll() async throws {
        let example = try XCTUnwrap(KitPiece.example)
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        defer { _ = MusicCore.close(piece: piece.id) }
        let answer = await PieceCore(piece: piece.id).roll(nil)
        let roll = try XCTUnwrap(answer.value)
        let notes = FingerNotes(roll: roll)
        XCTAssertEqual(notes.notes.count, roll.ids.count)
        XCTAssertEqual(Set(notes.notes.map(\.id)), Set(roll.ids))
        XCTAssertEqual(notes.notes.map(\.onset), notes.notes.map(\.onset).sorted())
        XCTAssertFalse(try XCTUnwrap(notes.notes.first).name.isEmpty)
    }

    /// The pencil has one tool on at a time (B-17, B-93): the fingers' tool puts the boundary tool away, which takes
    /// every tap on the sheet, and the other way round; put away, neither is on; «Пальцы» open
    /// is not the pencil's.
    func testThePencilHasOneToolOnAtATime() async throws {
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "ru", title: example.title).get()
        defer { _ = MusicCore.close(piece: piece.id) }
        let saved = PenMemory.saved()
        defer { PenMemory.keep(saved) }
        let session = PolkaPieceSession(piece: piece)
        session.score.scorePage = RecordingScorePage()
        let (signs, fingering) = (session.score.phraseSigns, session.score.fingering)
        let pencil = PolkaPencil(session)
        pencil.take(.boundary)
        XCTAssertEqual(pencil.tool, .boundary)
        pencil.take(.fingers)
        XCTAssertFalse(signs.tool)
        XCTAssertEqual(fingering.model.taking, .tool)
        XCTAssertEqual(pencil.tool, .fingers)
        pencil.take(.boundary)
        XCTAssertTrue(signs.tool)
        XCTAssertNil(fingering.model.taking)
        pencil.take(.draw(.marker))
        XCTAssertFalse(signs.tool)
        XCTAssertEqual(pencil.tool, .draw(.marker), "a finger draws")
        XCTAssertEqual(pencil.first, .draw(.marker), "the pencil opens with it again")
        pencil.take(.fingers)
        XCTAssertEqual(pencil.tool, .fingers)
        XCTAssertNil(session.score.penModel.drawing)
        pencil.take(nil)
        XCTAssertNil(pencil.tool)
        fingering.show(panel: true)
        pencil.take(nil)
        XCTAssertEqual(fingering.model.taking, .panel)
        XCTAssertNil(pencil.tool, "the panel shows no capsule")
    }

    /// E-stylus-45: the fill taken right from a tool that waits for a place, under which nothing is written, is there as the notes open.
    func testTheFillIsKeptComingFromThePhrasesAndTheFingers() async throws {
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "ru", title: example.title).get()
        defer { _ = MusicCore.close(piece: piece.id) }
        let saved = PenMemory.saved()
        defer { PenMemory.keep(saved) }
        let session = PolkaPieceSession(piece: piece), score = session.score, pencil = PolkaPencil(session)
        score.scorePage = RecordingScorePage()
        score.show(piece)
        score.shown = true
        await until { score.penModel.penOn }
        for tool in [PolkaPencilTool.boundary, .fingers] {
            pencil.take(tool)
            await until { !score.penModel.penOn }
            XCTAssertFalse(score.penModel.penOn)
            pencil.take(.draw(.fill))
            await until { score.penModel.penOn }
            XCTAssertTrue(score.penModel.penOn)
            XCTAssertEqual(pencil.tool, .draw(.fill))
        }
    }

    /// E-stylus-43: what the palm rubbed out as a finger comes back, and the stylus's press is one of its own.
    func testTheStylusTakesItsPalmsStrokeOver() {
        let ink = InkInput()
        var held: [String] = []
        var back = 0
        ink.rubs = { true }
        ink.unrubbed = { back += 1 }
        ink.penDown = { held.append("\($0 ? "down" : "up") \($1 ? "stylus" : "finger")") }
        ink.hold(true, pencil: false)
        ink.begins(at: .zero)
        ink.takesOver()
        XCTAssertEqual(back, 1)
        XCTAssertEqual(held, ["down finger", "up finger", "down stylus"])
        XCTAssertTrue(ink.down)
    }
}
