import Combine
import SwiftUI
import XCTest

@testable import MotiffLab

/// A project file as a later build writes it.
enum LaterBuild {
    static func file(_ data: Data) throws -> Data {
        var object = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        object["version"] = 28
        return try JSONSerialization.data(withJSONObject: object)
    }
}

/// How often a change was tried on a piece opened only to read, as the piece's screen is told it.
@MainActor
final class ReadOnlyTries {
    private(set) var count = 0
    private var told: AnyCancellable?

    init(of piece: Int32) {
        told = PieceEdits.shared.readOnlyTried.filter { $0 == piece }.sink { [weak self] _ in self?.count += 1 }
    }

    /// Waits until it was told `wanted` times: music-core's refusals come in the main actor's next turns.
    func reach(_ wanted: Int, file: StaticString = #filePath, line: UInt = #line) async {
        for _ in 0..<200 where count < wanted { try? await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(count, wanted, file: file, line: line)
    }
}

/// «Только чтение» (canvas NE-34; test 34 of 2026-12-29): a piece a later build saved says so in the top bar in place of the
/// pencil, and every change of it tried is told to the one window, whoever tries it.
@MainActor
final class PolkaReadOnlyTests: XCTestCase {
    private static let stroke: [String: Any] = ["id": "s1", "tool": "pen", "colour": "carmine", "size": 2, "bar": 1, "u": 0.1, "v": 0.2,
                                               "points": [0, 0, 0.5, 1, 1, 0.5], "pressure": 0.5]

    /// A piece with one stroke on it, saved by a later build and opened here.
    private func opened() async throws -> OpenPiece {
        let sample = try XCTUnwrap(OpenPiece.example)
        let example = try await OpenPiece.open(fileName: sample.fileName, data: sample.data, language: "en").get()
        let added = MusicCore.call(piece: example.id, "ink.add", facadeRequest(["strokes": [Self.stroke]]))
        XCTAssertFalse(PieceEdits.refused(added), added)
        let saved = try LaterBuild.file(Data(MusicCore.call(piece: example.id, "project.save").utf8))
        let piece = try await OpenPiece.open(fileName: "later.motiff.json", data: saved, language: "en").get()
        addTeardownBlock { _ = await MusicCore.run { [MusicCore.close(piece: example.id), MusicCore.close(piece: piece.id)] } }
        return piece
    }

    func testEveryChangeOfTheMusiciansWorkIsToldAndNothingElse() async throws {
        let piece = try await opened()
        XCTAssertTrue(piece.readOnly)
        let tries = ReadOnlyTries(of: piece.id)
        let edits = PieceEdits.shared.count(of: piece.id)
        let changes = [("ink.remove", #"{"ids": ["s1"]}"#), ("bookmark.add", #"{"span": {"onset": 0, "end": 480}}"#), ("phrases.edit", #"{"start": 14400}"#)]
        for (call, request) in changes {
            let answer = MusicCore.call(piece: piece.id, call, request)
            XCTAssertTrue(PieceEdits.refusedReadOnly(answer), "\(call): \(answer)")
        }
        await tries.reach(3)
        // The app's own saving, a look at the piece and what goes with its opening are no change of the musician's.
        XCTAssertTrue(PieceEdits.refusedReadOnly(MusicCore.call(piece: piece.id, "project.save")))
        XCTAssertFalse(PieceEdits.refused(MusicCore.call(piece: piece.id, "marks")))
        // A refusal is told in the main actor's next turns: they pass before the count is looked at.
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(tries.count, 3, "the app's own saving was told")
        XCTAssertFalse(piece.triesChange(), "nor may a name's dialog open")
        await tries.reach(4)
        XCTAssertEqual(PieceEdits.shared.count(of: piece.id), edits, "no change was made")
    }

    /// What is tried in the library over a piece that sounds is not this window's, nor another piece's change.
    func testTheWindowAnswersOnlyItsOwnPieceOnTheScreen() {
        XCTAssertTrue(PolkaReadOnlyHost.answers(7, on: 7, behind: false))
        XCTAssertFalse(PolkaReadOnlyHost.answers(7, on: 7, behind: true), "the library stands over it")
        XCTAssertFalse(PolkaReadOnlyHost.answers(8, on: 7, behind: false))
    }

    /// «Сведения о пьесе» of such a piece: the reason, never «Попробуйте ещё раз».
    func testItsDetailsNotKeptSayWhy() async throws {
        let piece = try await opened()
        let text = UIText.of("en")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("later-details.motiff.json")
        do {
            try await PieceDetailsFile.save(url, open: piece.id, title: "Other", composer: nil, tags: [])
            XCTFail("a later build's piece took new details")
        } catch {
            let said = PolkaLibraryDetails.problem(error, readOnly: true, text: text)
            XCTAssertEqual(said, (error as? ProjectError)?.message)
            XCTAssertNotEqual(said, text["polkaLibrary.details.notSaved"])
            XCTAssertEqual(PolkaLibraryDetails.problem(error, readOnly: false, text: text), text["polkaLibrary.details.notSaved"])
        }
    }

    /// E-later-3: what the eraser took from the page comes back, as music-core keeps it.
    func testAMarkNotTakenAwayIsDrawnAgain() async throws {
        let piece = try await opened()
        let score = Score(piece.id)
        let model = MarksModel(selection: SelectionModel()) { $0 }
        model.score = score
        let taken = await model.changeMarks(piece.id, .inkRemove, ["ids": ["s1"]])
        XCTAssertFalse(taken)
        XCTAssertEqual(score.page.drawn, [["s1"]])
        XCTAssertEqual(model.markCount, 1)
    }

    /// The bar is as wide with the sign as on the notes, a PDF and a recording alike, and in a third of the screen the lock
    /// takes the pencil's place, so nothing beside it moves.
    func testTheSignStandsBeforeTheBookmarksAndInAThirdInThePencilsPlace() {
        let text = UIText.of("ru")
        var piece = OpenPiece(id: 9_200_001, title: "Elise", pages: [], timemap: "")
        func size(_ width: CGFloat, inPencilPlace: Bool) -> CGSize {
            // In a stack, as in the bar: where the sign is nothing there is no view of its own to measure.
            OfferedSize.of(HStack { PolkaReadOnlySign(piece: piece, text: text, inPencilPlace: inPencilPlace) }.environment(\.polkaTopBarWidth, width), width: nil)
        }
        XCTAssertEqual(size(1_194, inPencilPlace: false).width, 0, "no sign on a piece of this build")
        piece.own = PieceSummary(answer: #"{"project": {"id": "p-1"}}"#)
        piece.own?.readOnly = true
        XCTAssertGreaterThan(size(1_194, inPencilPlace: false).width, 2 * PolkaSize.control, "with its word")
        XCTAssertEqual(size(834, inPencilPlace: false).width, PolkaSize.touchMin, accuracy: 0.5, "the lock alone")
        XCTAssertEqual(size(834, inPencilPlace: true).width, PolkaSize.control, accuracy: 0.5, "the pencil's place, empty")
        XCTAssertEqual(size(375, inPencilPlace: false).width, 0)
        XCTAssertEqual(size(375, inPencilPlace: true).width, PolkaSize.touchMin, accuracy: 0.5)
    }

    /// The window is as wide as the canvas has it, and longer where changes wait for the update.
    func testTheWindowSaysThatChangesWait() {
        let plain = OfferedSize.of(PolkaReadOnlyWindow(waits: false) {}, width: nil)
        let waits = OfferedSize.of(PolkaReadOnlyWindow(waits: true) {}, width: nil)
        XCTAssertEqual(plain.width, PolkaBarMeasure.readOnlyWindow, accuracy: 0.5)
        XCTAssertGreaterThan(waits.height, plain.height)
    }

    /// The score the marks are drawn on: which strokes were drawn, each time.
    @MainActor
    private final class Score: MarksScore {
        @MainActor
        final class Page: ScorePage {
            private(set) var drawn: [[String]] = []

            func run(_ command: PageCommand, _ argument: Any?) async throws -> Any? {
                if command == .draw {
                    let marks = (argument as? [String: Any])?["marks"] as? [[String: Any]] ?? []
                    drawn.append(marks.compactMap { $0["id"] as? String })
                }
                return nil
            }

            func post(_ command: PageCommand, _ argument: Any) {}
        }

        let page = Page()
        var scorePage: ScorePage { page }
        let pieceId: Int32?
        let shown = true
        let checkDrawerOpen = false

        init(_ piece: Int32) { pieceId = piece }

        func selectPassage(from start: Double, to end: Double) async {}
        func reveal(_ tick: Double) async {}
        func drawVersions() async {}
    }
}
