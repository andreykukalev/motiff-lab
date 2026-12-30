import XCTest
@testable import MotiffLab

/// «Распознать ноты» for several pieces (version 0.5): the PDF-only pieces are picked and filtered as «Без нот», the batch
/// is kept after each piece and carried on after a relaunch, and Motiff Lab's scan server reads at most 1000 pages a day for a
/// player, counted on this device.
@MainActor
final class RecognitionTests: XCTestCase {
    private var base: URL!
    private var defaults: UserDefaults!

    override func setUp() async throws {
        base = FileManager.default.temporaryDirectory.appendingPathComponent("RecognitionTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        defaults = UserDefaults(suiteName: "RecognitionTests-\(UUID().uuidString)")
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: base)
    }

    func testTheHostedServersPagesAreCountedByPlayerAndDay() {
        let day = Date(timeIntervalSince1970: 1_800_000_000)
        let next = day.addingTimeInterval(86_400)

        DailyPages.add(41, player: "andrei", on: day, defaults: defaults)
        DailyPages.add(9, player: "andrei", on: day, defaults: defaults)

        XCTAssertEqual(DailyPages.used(player: "andrei", on: day, defaults: defaults), 50)
        XCTAssertEqual(DailyPages.used(player: "andrei", on: next, defaults: defaults), 0, "a new day starts again")
        XCTAssertEqual(DailyPages.used(player: "someone", on: day, defaults: defaults), 0, "each player has their own")
        XCTAssertEqual(DailyPages.limit, 1000, "Andrei, 2026-11-13")
        XCTAssertEqual(DailyPages.minutes(41), 21)
        XCTAssertEqual(DailyPages.minutes(1), 1)
    }

    func testABatchIsKeptAddedToAndAfterARelaunchWaitsForContinue() {
        let queue = RecognitionQueue()
        queue.root = base
        let server = URL(string: "https://scan.example.org/")!
        let first = [RecognitionItem(file: "a.motiff.json", title: "Arabesque", pages: 5), RecognitionItem(file: "b.motiff.json", title: "Ballade", pages: 12)]

        queue.start(first, address: server, hosted: true)
        queue.start([RecognitionItem(file: "b.motiff.json", title: "Ballade", pages: 12), RecognitionItem(file: "c.motiff.json", title: "Clair", pages: 4)], address: server, hosted: true)

        XCTAssertEqual(queue.batch?.items.map(\.file), ["a.motiff.json", "b.motiff.json", "c.motiff.json"], "the same server: one batch, each piece once")
        XCTAssertEqual(queue.batch?.pagesLeft, 21)
        var kept = RecognitionStore.load(in: base)
        kept?.items[0].state = .reading
        RecognitionStore.save(kept, in: base)

        let again = RecognitionQueue()
        again.root = base
        again.restoreAndFollowJobs()

        XCTAssertEqual(again.batch?.items.first?.state, .queued, "a piece being read when the app closed is read again")
        XCTAssertTrue(again.interrupted)
        XCTAssertEqual(again.status(of: URL(fileURLWithPath: "/x/c.motiff.json"))?.title, "Clair")
        again.stop()
        XCTAssertNil(RecognitionStore.load(in: base))
    }

    func testThePieceOpenOnScreenIsLeftQueuedUntilItCloses() {
        var batch = RecognitionBatch(address: "https://scan.example.org/", hosted: false, items: [
            RecognitionItem(file: "a.motiff.json", title: "Arabesque", pages: 5), RecognitionItem(file: "b.motiff.json", title: "Ballade", pages: 12),
        ])

        XCTAssertEqual(RecognitionQueue.next(in: batch, open: "a.motiff.json"), 1, "the open piece is skipped: saving the screen would cover its notes")
        XCTAssertEqual(RecognitionQueue.next(in: batch, open: nil), 0)
        batch.items[1].state = .done
        XCTAssertNil(RecognitionQueue.next(in: batch, open: "a.motiff.json"), "only the open piece is left: it waits")
        XCTAssertEqual(RecognitionQueue.next(in: batch, open: nil), 0, "read once the screen closes")
    }

    func testOnlyPiecesThatAreOnlyAPdfArePickedAndFilteredWithoutNotes() {
        let pdf = LibraryEntry(url: URL(fileURLWithPath: "/p/a.motiff.json"), title: "Arabesque", composer: nil, tags: [], modified: Date())
        var away = pdf
        away.withoutNotes = true
        away.pdf = LibraryPdf(content: "a", isAway: true)
        away.pages = 5
        let notes = LibraryEntry(url: URL(fileURLWithPath: "/p/b.motiff.json"), title: "Ballade", composer: nil, tags: [], modified: Date())
        var query = LibraryQuery()
        query.material = .onlyPdf

        let shown = LibraryShelf.apply([away, notes], query, locale: Locale(identifier: "en"))

        XCTAssertEqual(shown.map(\.title), ["Arabesque"])
        XCTAssertTrue(query.narrows)
        XCTAssertNil(query.cleared.material)
    }

    func testAPdfPieceOnTheShelfSaysItHasNoNotesAndItsPages() async throws {
        let made = await LibraryLink.create(fileName: "Ballade.pdf", folder: "", sha256: String(repeating: "a", count: 64), bytes: 100, pages: 12)
        let url = base.appendingPathComponent("Ballade.motiff.json")
        try Data(try XCTUnwrap(made).utf8).write(to: url)
        let read = await PieceSummary.read(url)
        let summary = try XCTUnwrap(read)

        let line = LibraryEntry.of(ProjectFiles.Entry(url: url, modified: Date()), summary)

        XCTAssertTrue(line.withoutNotes)
        XCTAssertEqual(line.pages, 12)
        XCTAssertEqual(RecognitionQueue.item(url, summary).pages, 12)
    }

    func testTheTimeLeftComesOnlyFromThePagesTimed() {
        let queue = RecognitionQueue()
        queue.root = base
        XCTAssertNil(queue.minutesLeft)
        queue.start([RecognitionItem(file: "a.motiff.json", title: "A", pages: 3)], address: URL(string: "https://scan.example.org/")!, hosted: false)
        XCTAssertNil(queue.minutesLeft, "before the first page is back")
        queue.stop()
    }

    func testAPieceGoneFromTheLibraryIsSaidInBothLanguages() {
        let english = UIText(language: "en"), russian = UIText(language: "ru")
        XCTAssertEqual(english["recognition.failMissing"], "The piece is no longer in the library")
        XCTAssertEqual(russian["recognition.failMissing"], "Пьесы больше нет в библиотеке")
    }

    /// v1.5 r-2b: notes read for a piece the player deleted meanwhile are not written back, which made the piece come back,
    /// nor over the piece a new import of the same PDF saved under its file's name (review); the batch says it is no longer
    /// in the library. The piece that is still there, its id the one read at the start, is written.
    func testNotesReadForAPieceDeletedMeanwhileAreNotWrittenBack() async throws {
        let missing = RecognitionFailure(reason: "")
        let gone = base.appendingPathComponent("Gone.motiff.json")
        let refused = await RecognitionQueue.write("{}", to: gone, project: "p_pages", words: nil)
        XCTAssertEqual(refused, missing)
        XCTAssertFalse(FileManager.default.fileExists(atPath: gone.path), "not made again")

        let here = try ScanSupport.pdfPiece(in: base)
        let theNewOne = try Data(contentsOf: here)
        let overAnother = await RecognitionQueue.write("{}", to: here, project: "p_deleted", words: nil)
        XCTAssertEqual(overAnother, missing, "the file under the name is another piece's now")
        XCTAssertEqual(try Data(contentsOf: here), theNewOne, "and stays as it was")
        let written = await RecognitionQueue.write("{}", to: here, project: "p_pages", words: nil)
        XCTAssertNil(written)
        XCTAssertEqual(try String(contentsOf: here, encoding: .utf8), "{}")
    }
}
