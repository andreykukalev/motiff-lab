import Foundation
import XCTest

@testable import MotiffLab

extension ScoreController {
    /// The call as the UX baseline's tests still have it (tests/ipad/Baseline, changed only by Andrei's merge): the page
    /// has no theme since #1284. Goes with their next change.
    func show(_ piece: OpenPiece, dark: Bool) { show(piece) }
}

/// The kit's piece saved to a project file and open on a piece screen's session wired as the screen wires it, its sound
/// loaded and its three phrases marked and read (KitPiece.phraseEnds); the page is a stand-in that answers nothing
/// (RecordingScorePage). The test closes it.
@MainActor
final class OpenedKitSession {
    let session: PolkaPieceSession
    let units: [PhraseUnit]
    private let folder: URL

    private init(session: PolkaPieceSession, units: [PhraseUnit], folder: URL) {
        self.session = session
        self.units = units
        self.folder = folder
    }

    /// The piece never left before, unless the test then says it was (`leave`). With no `sound`, as where another app
    /// holds the audio, the player loads nothing; not `resumed`, the piece is still on its way back to where it was left.
    static func open(sound: Bool = true, resumed: Bool = true) async throws -> OpenedKitSession {
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        var piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "ru", title: example.title).get()
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = ProjectFiles.newURL(for: example.title, in: folder)
        try await ProjectFiles.save(piece: piece.id, to: url)
        piece.file = url
        KitPiece.markPhrases(of: piece.id)
        let kit = try await wired(piece, folder: folder, sound: sound)
        if resumed { await kit.session.offers.asLeft.resume() }
        return kit
    }

    /// The piece's file, as the session closed it, opened anew on a session of its own, as another visit opens it.
    func reopened() async throws -> OpenedKitSession {
        let url = try XCTUnwrap(session.piece.file)
        let piece = try await OpenPiece.open(fileName: url.lastPathComponent, data: Data(contentsOf: url), language: "ru").get()
        return try await Self.wired(piece, folder: folder)
    }

    private static func wired(_ piece: OpenPiece, folder: URL, sound: Bool = true) async throws -> OpenedKitSession {
        let session = PolkaPieceSession(piece: piece)
        session.score.scorePage = RecordingScorePage()
        session.score.show(piece)
        if sound { await session.player.load(piece: piece.id) }
        session.wire()
        await session.score.selectionModel.loadPhrases(of: piece.id)
        let units = try XCTUnwrap(session.score.selectionModel.phrases?.units)
        XCTAssertEqual(units.count, 3, "the kit's three phrases")
        return OpenedKitSession(session: session, units: units, folder: folder)
    }

    /// The sound stopped, the piece closed and its file gone.
    func close() {
        session.player.shutdown()
        _ = MusicCore.close(piece: session.piece.id)
        try? FileManager.default.removeItem(at: folder)
    }

    /// Where the piece was left, as music-core keeps it; nil with no point.
    func left() async -> ResumePlace? {
        let id = session.piece.id
        return ResumePlace(answer: await MusicCore.run { PieceCore(piece: id).send(.resume) })
    }

    /// Keeps `passage` and the cursor `at` as where the piece was left, as a visit before would have.
    func leave(passage: Range<Double>?, at: Double, tempoPercent: Int = 100, hands: PlayerHands? = nil, loop: Bool = true) async {
        let id = session.piece.id
        let request = ResumePlace.saveRequest(id: nil, passage: passage, at: at, focused: false, tempoPercent: tempoPercent,
                                              hands: hands, loop: loop, now: Date())
        _ = await MusicCore.run { PieceCore(piece: id).send(.resumeSave, request) }
    }
}

extension XCTestCase {
    /// Leaves the screen and waits for the piece's file to be written.
    @MainActor
    func leave(_ session: PolkaPieceSession) async {
        let written = expectation(description: "the file written as the screen went")
        session.disappeared { _ in written.fulfill() }
        await fulfillment(of: [written], timeout: 10)
    }
}
