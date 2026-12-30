import XCTest

@testable import MotiffLab

/// The kit's piece with three phrases, open as the piece's screen wires it, for the tests of what the assistant does in it by the
/// musician's words: each goes from the model's call through music-core (`assistant.call`) to the piece's own models.
@MainActor
class PolkaActsTestCase: XCTestCase {
    let beside = PolkaPlacesBeside()
    private var opened: PolkaPieceSession?

    override func tearDown() async throws {
        if let opened {
            opened.player.shutdown()
            _ = MusicCore.close(piece: opened.piece.id)
        }
        opened = nil
        try await super.tearDown()
    }

    func open() async throws -> (session: PolkaPieceSession, units: [PhraseUnit]) {
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "ru", title: example.title).get()
        KitPiece.markPhrases(of: piece.id)
        let session = PolkaPieceSession(piece: piece)
        opened = session
        session.score.scorePage = RecordingScorePage()
        session.score.show(piece)
        await session.player.load(piece: piece.id)
        session.wire()
        await session.score.selectionModel.loadPhrases(of: piece.id)
        await session.labels.read()
        await until { session.soundWaits == nil }
        session.tools.acts.session = session
        session.tools.acts.beside = beside
        let units = try XCTUnwrap(session.score.selectionModel.phrases?.units)
        XCTAssertEqual(units.count, 3)
        return (session, units)
    }

    /// The model's call `tool` for the question `words`, run in music-core and done in the piece; whether it was done.
    @discardableResult
    func ask(_ session: PolkaPieceSession, _ tool: String, _ arguments: String = "{}", words: String = "?", question: String = "q1") async throws -> Bool {
        let call = AssistantToolCall(id: "c", name: tool, arguments: try XCTUnwrap(JSONValue.parse(arguments), arguments))
        let answer = await AssistantAsker.run(call, asked: ["question": .string(words)], place: nil, piece: session.piece.id)
        let act = try XCTUnwrap(AssistantActCall(answer), "\(tool): \(answer.text)")
        return await session.tools.acts.act(act.tool, act.action, for: question)
    }

    func phrase(_ number: Int) -> String { #"{"bars": null, "phrase": \#(number), "part": null}"# }
    func bars(_ from: Int, _ to: Int) -> String {
        #"{"bars": {"from": \#(from), "fromBeat": null, "to": \#(to), "toBeat": null}, "phrase": null, "part": null}"#
    }
    func chosen(_ session: PolkaPieceSession) -> Range<Double>? { session.labels.placeTicks }

    func tempo(_ session: PolkaPieceSession, _ share: Double) -> SaidWords {
        PolkaTempoWords(session.text, session.player.tempo.reading).said(share)
    }
}
