import XCTest
@testable import MotiffLab

/// «Распознать ноты» for several pieces (version 0.5): the PDF-only pieces are picked and filtered as «Без нот», the batch
/// is kept after each piece and carried on after a relaunch, and Motiff Lab's server reads at most 1000 pages a day for a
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
        away.pages = 5
        let notes = LibraryEntry(url: URL(fileURLWithPath: "/p/b.motiff.json"), title: "Ballade", composer: nil, tags: [], modified: Date())
        var query = LibraryQuery()
        query.withoutNotes = true

        let shown = LibraryShelf.apply([away, notes], query, locale: Locale(identifier: "en"))

        XCTAssertEqual(shown.map(\.title), ["Arabesque"])
        XCTAssertTrue(query.narrows)
        XCTAssertFalse(query.cleared.withoutNotes)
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

    func testTheBatchBarIsASegmentAPieceAndSaysThePieceAndPageBeingRead() {
        var batch = RecognitionBatch(address: "https://scan.example.org/", hosted: false, items: [
            RecognitionItem(file: "a.motiff.json", title: "A", pages: 2, state: .done),
            RecognitionItem(file: "b.motiff.json", title: "B", pages: 4, state: .reading),
            RecognitionItem(file: "c.motiff.json", title: "C", pages: 3),
        ])
        let reading = (file: "b.motiff.json", progress: ScanProgress(pages: 4).read(after: 40_000))
        let english = UIText(language: "en")

        XCTAssertEqual(RecognitionTop.segments(batch, reading), [
            ProgressSegments.Segment(state: .done),
            ProgressSegments.Segment(state: .current, filled: 0.25),
            ProgressSegments.Segment(state: .waiting),
        ])
        XCTAssertEqual(RecognitionTop.reading(batch, reading, minutes: 4, english), "Piece 2 of 3 · page 2 of 4 · about 4 min. left")
        XCTAssertNil(RecognitionTop.reading(batch, nil, minutes: nil, english), "no time is told before a page is timed")
        batch.items[1].state = .failed
        XCTAssertEqual(RecognitionTop.segments(batch, nil)[1], ProgressSegments.Segment(state: .done), "a piece that did not work is read too")
    }

    func testTheTimeLeftComesOnlyFromThePagesTimed() {
        let queue = RecognitionQueue()
        queue.root = base
        XCTAssertNil(queue.minutesLeft)
        queue.start([RecognitionItem(file: "a.motiff.json", title: "A", pages: 3)], address: URL(string: "https://scan.example.org/")!, hosted: false)
        XCTAssertNil(queue.minutesLeft, "before the first page is back")
        queue.stop()
    }

    func testTheWordsOfTheBatchAreInBothLanguages() {
        var keys = ["queued", "reading", "done", "failed"].map { "recognition.state." + $0 }
        keys += ["limit", "offline", "signIn", "signInAgain", "signInUnavailable", "needsPro", "unreachable"].map { "recognition.stopped." + $0 }
        keys += ["recognition.selectAll", "folderImport.selectAll"]
        for language in ["en", "ru"] {
            let text = UIText(language: language)
            for key in keys { XCTAssertNotEqual(text[key], key, "\(language): \(key)") }
        }
        XCTAssertEqual(UIText(language: "ru")["recognition.recognise"], "Распознать ноты", "the consent's button, as on one PDF (#479)")
        XCTAssertEqual(UIText(language: "en").format("recognition.running", "0", "1"), "Reading the notes: 0 of 1 done", "the banner, in the web app's words")
        XCTAssertEqual(UIText(language: "ru").count("recognition.pieces", 8), "8 пьес")
    }

    func testTheConsentAndTheBatchSpeakInTheIPadsWordsNotTheComputers() {
        // Andrei's answer 12 (2026-11-17): the iPad's own wording, «на этом устройстве», not the web's «на этом компьютере».
        let english = UIText(language: "en"), russian = UIText(language: "ru")
        XCTAssertEqual(english.format("recognition.whereHere", "192.168.1.5"), "The PDFs go to the recognition server on this device (192.168.1.5); they do not leave it.")
        XCTAssertEqual(russian.format("recognition.whereHere", "192.168.1.5"), "PDF уйдут на сервер распознавания на этом устройстве (192.168.1.5) и не покинут его.")
        XCTAssertEqual(english.format("recognition.whereOwn", "scan.example.org"), "The PDFs go to your recognition server at scan.example.org.")
        XCTAssertEqual(russian.format("recognition.whereOwn", "scan.example.org"), "PDF уйдут на ваш сервер распознавания scan.example.org.")
        XCTAssertEqual(english["recognition.whereHosted"], "The PDFs go to the Motiff Lab recognition server, which deletes them once read.")
        XCTAssertEqual(russian["recognition.whereHosted"], "PDF уйдут на сервер распознавания Motiff Lab, который удалит их после чтения.")
        XCTAssertEqual(english.format("recognition.todayLine", "3", "1000"), "3 of the 1000 pages a day on the Motiff Lab server")
        XCTAssertEqual(russian.format("recognition.todayLine", "3", "1000"), "3 из 1000 страниц дневного лимита на сервере Motiff Lab")
        XCTAssertEqual(english["recognition.whatLine"], "The notes go into these same pieces. The PDFs and the marks on them stay as they are.")
        XCTAssertEqual(english.format("recognition.finished", "2", "3"), "Notes recognised: 2 of 3")
        XCTAssertEqual(english["recognition.failMissing"], "The piece is no longer in the library")
        XCTAssertEqual(russian["recognition.failMissing"], "Пьесы больше нет в библиотеке")
    }

    func testSelectAllPicksEveryPieceShownWithoutNotesOrNone() {
        func entry(_ name: String, withoutNotes: Bool) -> LibraryEntry {
            var entry = LibraryEntry(url: URL(fileURLWithPath: "/p/\(name)"), title: name, composer: nil, tags: [], modified: Date())
            entry.withoutNotes = withoutNotes
            return entry
        }
        let shown = [entry("a", withoutNotes: true), entry("b", withoutNotes: true), entry("c", withoutNotes: false)]
        let a = shown[0].url, b = shown[1].url, other = URL(fileURLWithPath: "/p/other")

        XCTAssertEqual(LibraryMarks.all([a, other], shown: shown), [a, b, other])
        XCTAssertEqual(LibraryMarks.all([a, b, other], shown: shown), [other])
    }

    /// v1.5 r-2b: notes read for a piece the player deleted meanwhile are not written back, which made the piece come back,
    /// nor over the piece a new import of the same PDF saved under its file's name (review); the batch says it is no longer
    /// in the library. The piece that is still there, its id the one read at the start, is written.
    func testNotesReadForAPieceDeletedMeanwhileAreNotWrittenBack() async throws {
        let russian = UIText(language: "ru")
        let missing = RecognitionFailure(reason: "Пьесы больше нет в библиотеке")
        let gone = base.appendingPathComponent("Gone.motiff.json")
        let refused = await RecognitionQueue.write("{}", to: gone, project: "p_pages", text: russian)
        XCTAssertEqual(refused, missing)
        XCTAssertFalse(FileManager.default.fileExists(atPath: gone.path), "not made again")

        let here = try ScanSupport.pdfPiece(in: base)
        let theNewOne = try Data(contentsOf: here)
        let overAnother = await RecognitionQueue.write("{}", to: here, project: "p_deleted", text: russian)
        XCTAssertEqual(overAnother, missing, "the file under the name is another piece's now")
        XCTAssertEqual(try Data(contentsOf: here), theNewOne, "and stays as it was")
        let written = await RecognitionQueue.write("{}", to: here, project: "p_pages", text: russian)
        XCTAssertNil(written)
        XCTAssertEqual(try String(contentsOf: here, encoding: .utf8), "{}")
    }
}
