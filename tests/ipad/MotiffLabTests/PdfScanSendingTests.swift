import XCTest
@testable import MotiffLab

/// The pages of a PDF only the scan server reads (canvas B-77, B-78, B-140): sent once the musician said so, their notes put into the
/// piece, why they came to nothing, and the server left with nothing of them either way.
@MainActor
final class PdfScanSendingTests: XCTestCase {
    private var folder: URL!
    private var defaults: UserDefaults!
    /// The queue's owner, as the library is in the app.
    private var held: PdfNotesReadings!

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("sending-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("Library"), withIntermediateDirectories: true)
        defaults = try XCTUnwrap(UserDefaults(suiteName: "PdfScanSendingTests"))
        defaults.removePersistentDomain(forName: "PdfScanSendingTests")
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
        defaults.removePersistentDomain(forName: "PdfScanSendingTests")
    }

    private let target = ScanTarget(address: ScanSupport.server, account: Account(options: nil), session: StubAPI.session())

    /// A PDF of two photos on the screen, found to be a scan.
    private func scan() async throws -> (reading: PdfNotesReading, piece: OpenPiece) {
        let place = folder.appendingPathComponent("Library")
        let library = LibraryModel(language: "ru", folder: { place }, defaults: defaults)
        let picked = folder.appendingPathComponent("Photos.pdf")
        try ScanSupport.scannedPdf(pages: 2).write(to: picked)
        await library.open(.success(picked))
        let piece = try XCTUnwrap(library.piece)
        addTeardownBlock { _ = await MusicCore.run { MusicCore.close(piece: piece.id) } }
        let checks = PdfChecks(library: library, file: PdfCheckFile(url: folder.appendingPathComponent("PdfChecks.json")))
        held = PdfNotesReadings(library: library, checks: checks)
        let reading = try XCTUnwrap(held.reading(of: piece))
        reading.opened(piece.id)
        reading.look()
        try await ScanSupport.wait("found to be a scan") { reading.toSend != nil }
        XCTAssertEqual(reading.toSend?.forServer, [1, 2])
        XCTAssertEqual(reading.stage, .none, "«Распознать» is offered as for any other")
        return (reading, piece)
    }

    private func status(_ state: String, _ first: String, _ second: String) -> StubAPI.Answer {
        ScanSupport.json(["id": "j1", "state": state, "etaSeconds": 30,
                          "pages": [["page": 1, "engines": ["homr": first]], ["page": 2, "engines": ["homr": second]]] as [[String: Any]]])
    }

    /// The server takes the PDF as job j1, which stands at `status`.
    private func server(_ status: StubAPI.Answer) {
        StubAPI.reset([
            "http://scan.test/health": ScanSupport.health, "POST http://scan.test/jobs": ScanSupport.answer(202, #"{"id": "j1", "status": "/jobs/j1"}"#),
            "http://scan.test/jobs/j1": status, "http://scan.test/jobs/j1/result": ScanSupport.result("j1", [(1, "C"), (2, "D")]),
        ])
    }

    func testThePagesSentComeBackAsNotesOfThePiece() async throws {
        let (reading, piece) = try await scan()
        server(status("running", "read", "reading"))
        reading.send(to: target)
        XCTAssertEqual([reading.page, reading.count], [0, 2], "nothing is read before it is sent")
        try await ScanSupport.wait("the first page read") { reading.page == 1 }
        XCTAssertTrue(reading.isSent)
        XCTAssertEqual(reading.sentPercent, 50)
        XCTAssertEqual(reading.stage, .reading(page: 1, count: 2, stoppable: true))

        StubAPI.answer(["http://scan.test/jobs/j1": status("done", "read", "read")])
        try await ScanSupport.wait("the notes", seconds: 60) { reading.step == .ready }
        let kept = try await PieceSummary.read(XCTUnwrap(piece.file))
        XCTAssertEqual([kept?.hasNotes, kept?.document], [true, true], "beside its PDF")
        try await ScanSupport.wait("nothing of it stays on the server") { ScanSupport.sent("DELETE", "jobs/j1") == 1 }
    }

    func testStoppedTheServerDeletesItAndThePdfIsAsItWas() async throws {
        let (reading, piece) = try await scan()
        server(status("running", "read", "reading"))
        reading.send(to: target)
        try await ScanSupport.wait("the first page read") { reading.page == 1 }
        reading.stop()
        try await ScanSupport.wait("deleted") { ScanSupport.sent("DELETE", "jobs/j1") == 1 }
        XCTAssertFalse(reading.isSent)
        XCTAssertNil(reading.trouble(UIText.of("ru")), "the musician stopped it")
        let kept = try await PieceSummary.read(XCTUnwrap(piece.file))
        XCTAssertEqual(kept?.hasNotes, false)
    }

    /// B-140: why is said until the pages are sent again, also once the piece was left.
    func testAMonthUsedUpIsSaidAndThePagesMayBeSentAgain() async throws {
        let (reading, piece) = try await scan()
        server(status("done", "read", "read"))
        StubAPI.answer(["POST http://scan.test/jobs": ScanSupport.answer(402, #"{"code": "limit", "counter": "pages", "left": 1}"#)])
        reading.send(to: target)
        try await ScanSupport.wait("refused") { if case .unsent = reading.step { true } else { false } }
        XCTAssertEqual(reading.trouble(UIText.of("ru")), "Страниц сканов и фото в этом месяце осталось 1, здесь их больше.")
        XCTAssertEqual(reading.stage, .none)
        reading.left(piece.id)
        XCTAssertNotNil(reading.trouble(UIText.of("ru")))

        reading.opened(piece.id)
        server(status("done", "read", "read"))
        reading.send(to: target)
        try await ScanSupport.wait("the notes", seconds: 60) { reading.step == .ready }
    }

    /// E-pdf-68: the musician's yes is taken back before the server answers, so nothing goes.
    func testStoppedWhileTheServerWakesNothingIsSent() async throws {
        let (reading, _) = try await scan()
        server(status("done", "read", "read"))
        var health = ScanSupport.health
        health.delay = 1
        StubAPI.answer(["http://scan.test/health": health])
        reading.send(to: target)
        try await ScanSupport.wait("the server asked") { ScanSupport.sent("GET", "health") == 1 }
        reading.stop()
        try await Task.sleep(for: .seconds(2))
        XCTAssertEqual(ScanSupport.sent("POST", "jobs"), 0)
    }

    /// E-pdf-64: the piece is left while its pages wait for their turn: its PDF comes out of its file.
    func testAPieceLeftBeforeItsTurnIsSentAllTheSame() async throws {
        let (reading, piece) = try await scan()
        reading.left(piece.id)
        let pdf = await reading.document()
        XCTAssertEqual(pdf?.data.prefix(4), Data("%PDF".utf8))
        server(status("done", "read", "read"))
        reading.send(to: target)
        try await ScanSupport.wait("the notes", seconds: 60) { reading.step == .ready }
        XCTAssertEqual(ScanSupport.sent("POST", "jobs"), 1)
    }

    /// E-pdf-67: the connection lost on the way is said and ends after a while; sent again, the same job is gone on with.
    func testAConnectionLostEndsAndTheJobIsGoneOnWith() async throws {
        let (reading, _) = try await scan()
        server(status("running", "read", "reading"))
        var said: [String?] = []
        reading.send(to: target) { _ in
            said.append(reading.progress.sent?.state)
            StubAPI.answer(["http://scan.test/jobs/j1": StubAPI.Answer(status: 0, body: Data(), failure: .notConnectedToInternet)])
        }
        try await ScanSupport.wait("given up") { reading.step == .unsent(.offline) }
        XCTAssertEqual(said, ["running"] + Array(repeating: "offline", count: ScanJobs.mostAsks - 1))
        XCTAssertEqual(reading.page, 1, "where the pages were stays")
        XCTAssertEqual(ScanSupport.sent("DELETE", "jobs/j1"), 0, "the server goes on with it")

        said = []
        reading.send(to: target) { _ in
            said.append(reading.progress.sent?.state)
            StubAPI.answer(["http://scan.test/jobs/j1": self.status("done", "read", "read")])
        }
        try await ScanSupport.wait("the notes", seconds: 60) { reading.step == .ready }
        XCTAssertEqual(said, ["offline"], "said at once while there is still none")
        XCTAssertEqual(ScanSupport.sent("POST", "jobs"), 1, "not sent twice")
        try await ScanSupport.wait("deleted") { ScanSupport.sent("DELETE", "jobs/j1") == 1 }
    }

    /// The same of a silent server; a job it has no more is sent again.
    func testAJobTheServerHasNoMoreIsSentAgain() async throws {
        let (reading, _) = try await scan()
        server(ScanSupport.answer(500, ""))
        reading.send(to: target) { _ in }
        try await ScanSupport.wait("given up") { if case .unsent = reading.step { true } else { false } }
        XCTAssertEqual(ScanSupport.sent("DELETE", "jobs/j1"), 0, "a failing server may still read it")
        StubAPI.answer(["http://scan.test/jobs/j1": ScanSupport.answer(404, #"{"message": "No such job."}"#)])
        reading.send(to: target) { _ in StubAPI.answer(["http://scan.test/jobs/j1": self.status("done", "read", "read")]) }
        try await ScanSupport.wait("sent again") { ScanSupport.sent("POST", "jobs") == 2 }
    }

    /// B-140: told once, in the panel or over the pages, and the reason stays for both.
    func testWhyIsToldOnce() async throws {
        let (reading, _) = try await scan()
        server(ScanSupport.health)
        StubAPI.answer(["POST http://scan.test/jobs": ScanSupport.answer(402, #"{"code": "limit", "counter": "pages", "left": 0}"#)])
        reading.send(to: target)
        try await ScanSupport.wait("refused") { if case .unsent = reading.step { true } else { false } }
        func tells() -> Bool { PolkaPdfNotesFollow.tells(reading.step, told: reading.isTold, asking: false, panelsAway: false, covered: false) }
        XCTAssertTrue(tells())
        reading.told()
        XCTAssertFalse(tells())
        XCTAssertNotNil(reading.trouble(UIText.of("ru")))
        reading.send(to: target)
        XCTAssertFalse(reading.isTold)
    }

    /// Of a PDF with some pages photographed only those go; one with none is not sent at all.
    func testOnlyAPdfWithPicturesOfPagesIsForTheServer() {
        func check(_ kind: PdfCheck.Kind, _ reasons: String...) -> PdfCheck {
            PdfCheck(kind: kind, read: [1], unread: reasons.enumerated().map { PdfCheck.Unread(page: $0.offset + 2, reason: $0.element) })
        }
        XCTAssertEqual(check(.part, "image", "font").forServer, [2, 3])
        XCTAssertEqual(check(.part, "font").forServer, [])
        XCTAssertEqual(check(.text, "image").forServer, [], "a picture among words")
    }

    func testEachPageSaysWhereItIs() {
        let text = UIText.of("ru")
        func words(_ engines: [String: String]) -> String { PolkaScanWords.state(of: ScanJobStatus.Page(page: 1, engines: engines), text).words }
        XCTAssertEqual(words([:]), "ждёт очереди")
        XCTAssertEqual(words(["homr": "waiting"]), "ждёт очереди")
        XCTAssertEqual(words(["homr": "read", "audiveris": "reading"]), "читается…")
        XCTAssertEqual(words(["homr": "not_read", "audiveris": "read"]), "прочитана")
        XCTAssertEqual(words(["homr": "not_read"]), "не прочиталась")
    }
}
