import Combine
import XCTest
@testable import MotiffLab

/// The notes of several PDFs read one after another from the library (canvas L2-09; #1429): the queue, what the rows and the
/// panel «Распознать ноты» (PD-21, PD-22) say, and the list «iPad прочитает ноты», which keeps its pieces meanwhile.
@MainActor
final class PdfNotesQueueTests: XCTestCase {
    private var folder: URL!
    private var defaults: UserDefaults!
    /// The queue's owner, as the library is in the app.
    private var held: PdfNotesReadings!
    private let whole = PdfCheck(kind: .whole, read: [1, 2, 3], unread: [])

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("queue-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("Library"), withIntermediateDirectories: true)
        defaults = try XCTUnwrap(UserDefaults(suiteName: "PdfNotesQueueTests"))
        defaults.removePersistentDomain(forName: "PdfNotesQueueTests")
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
        defaults.removePersistentDomain(forName: "PdfNotesQueueTests")
    }

    private var checksFile: PdfCheckFile { PdfCheckFile(url: folder.appendingPathComponent("PdfChecks.json")) }

    /// A library with `pdf` added once under each of the names, and none open.
    private func library(_ pdf: Data, _ names: [String]) async throws -> LibraryModel {
        let place = folder.appendingPathComponent("Library")
        let library = LibraryModel(language: "ru", folder: { place }, defaults: defaults)
        for name in names {
            let picked = folder.appendingPathComponent(name)
            try pdf.write(to: picked)
            await library.open(.success(picked))
            let piece = try XCTUnwrap(library.piece)
            library.piece = nil
            _ = await MusicCore.run { MusicCore.close(piece: piece.id) }
        }
        await library.reload()
        return library
    }

    /// #1429: three asked for in the library are read in their order, one at a time; one is taken out of the queue; none opens.
    func testThePiecesAskedForInTheLibraryAreReadOneAtATime() async throws {
        let elise = try Data(contentsOf: ScanSupport.promenade.deletingLastPathComponent().appendingPathComponent("fur-elise-a4.pdf"))
        let library = try await self.library(elise, ["A.pdf", "B.pdf", "C.pdf"])
        let checks = PdfChecks(library: library, file: checksFile)
        let readings = PdfNotesReadings(library: library, checks: checks)
        held = readings
        let entries = library.entries.sorted { $0.title < $1.title }
        XCTAssertEqual(entries.count, 3)
        await checks.keep(whole, of: entries[0].url, project: entries[0].project)
        func row(_ index: Int) -> PolkaLibraryReading {
            PolkaLibraryReading.of(readings.reading(of: entries[index]), checks.marks.of(entries[index]), UIText.of("ru"))
        }
        XCTAssertEqual(row(0), PolkaLibraryReading(offer: .read))

        for entry in entries { readings.start(entry) }
        let waits = PolkaLibraryReading(words: "В очереди", offer: .cancel)
        XCTAssertEqual([row(0), row(1), row(2)], [waits, waits, waits])
        let asked = entries.compactMap { readings.reading(of: $0) }
        var steps: [String] = []
        let watching = asked.enumerated().map { index, reading in reading.$step.dropFirst().sink { steps.append("\(index) \($0)") } }
        defer { watching.forEach { $0.cancel() } }
        asked[1].stop()
        XCTAssertEqual(row(1), PolkaLibraryReading(offer: .read))

        try await ScanSupport.wait("the last is read", seconds: 90) { asked[2].step == .ready }
        XCTAssertEqual(steps, ["1 none", "0 reading", "0 placing", "0 ready", "2 reading", "2 placing", "2 ready"])
        XCTAssertNil(library.piece, "no piece opens by itself")
        XCTAssertEqual(entries.map { entry in library.entries.first { $0.url == entry.url }?.pdf == nil }, [true, false, true])
    }

    /// A reading that waits for its PDF to come from the cloud, for ever here.
    private final class Turn: PdfNotesTurn {
        private(set) var began = 0
        private var waiting: [CheckedContinuation<Void, Never>] = []

        func read() async {
            began += 1
            await withCheckedContinuation { waiting.append($0) }
        }

        func end() {
            waiting.forEach { $0.resume() }
            waiting = []
        }
    }

    /// One cancelled while it cannot go on holds nobody up, and its end, late, starts nothing.
    func testAReadingCancelledGivesWayToTheNextAtOnce() async throws {
        let (queue, first, second, third) = (PdfNotesQueue(), Turn(), Turn(), Turn())
        for turn in [first, second, third] { queue.add(turn, ahead: false) }
        try await ScanSupport.wait("the first") { first.began == 1 }
        XCTAssertEqual(second.began, 0)
        queue.remove(first)
        try await ScanSupport.wait("the second") { second.began == 1 }
        queue.add(first, ahead: true)
        first.end()
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual([first.began, third.began], [1, 0], "the second is still being read")
        second.end()
        try await ScanSupport.wait("the first again") { first.began == 2 }
        first.end()
        try await ScanSupport.wait("the third") { third.began == 1 }
        third.end()
    }

    /// The rows under the finger do not move as one is asked for: a narrow row is as high in the queue as before.
    func testANarrowRowKeepsItsHeight() async throws {
        let library = try await self.library(ScanSupport.scannedPdf(pages: 1), ["Photos.pdf"])
        let checks = PdfChecks(library: library, file: checksFile)
        let readings = PdfNotesReadings(library: library, checks: checks)
        held = readings
        let entry = try XCTUnwrap(library.entries.first)
        await checks.keep(whole, of: entry.url, project: entry.project)
        func height() -> CGFloat {
            let row = PolkaLibraryRow(entry: entry, compact: true, place: PolkaLibraryRowPlace(), reads: true, text: UIText.of("ru"), act: {}, more: [])
                .environmentObject(PolkaLibraryFacts(language: "ru")).environmentObject(checks).environmentObject(readings)
            return OfferedSize.of(row, width: 375 - 2 * PolkaSpace.lg).height
        }
        let before = height()
        XCTAssertGreaterThan(before, PolkaLibraryMeasure.readRow, "the button is under the words")
        readings.start(entry)
        XCTAssertEqual(readings.reading(of: entry)?.step, .queued)
        XCTAssertEqual(height(), before, accuracy: 1)
        readings.reading(of: entry)?.stop()
    }

    func testARowSaysHowFarItsNotesAre() {
        let text = UIText.of("ru")
        func row(_ step: PdfNotesReading.Step, _ mark: PdfMark?) -> PolkaLibraryReading { .of(step, page: 5, count: 5, mark, text) }
        let readable = PdfMark.checked(whole)
        XCTAssertEqual(row(.placing, readable), PolkaLibraryReading(words: "Читаю ноты · 5 из 5"), "nothing is left to cancel")
        XCTAssertEqual(row(.failed, readable), PolkaLibraryReading(words: "Ноты прочитать не получилось", offer: .read))
        XCTAssertEqual(row(.failed, .away), PolkaLibraryReading(), "it says that it is not here")
        let scan = PdfCheck(kind: .scan, read: [], unread: [])
        XCTAssertEqual([row(.refused(scan), .checked(scan)), row(.none, .checked(scan)), row(.none, nil)], Array(repeating: PolkaLibraryReading(), count: 3))
    }

    /// The list «iPad прочитает ноты» keeps the pieces it has shown until it is chosen anew.
    func testAPieceKeepsItsPlaceInTheListUntilItIsChosenAnew() async throws {
        let library = try await self.library(ScanSupport.scannedPdf(pages: 1), ["Photos.pdf"])
        let browser = PolkaLibraryBrowser(library: library, defaults: defaults, checksFile: checksFile)
        browser.section = .pieces
        let entry = try XCTUnwrap(library.entries.first)
        await browser.checks.keep(whole, of: entry.url, project: entry.project)
        library.query.material = .readable
        try await ScanSupport.wait("listed") { browser.list.found == 1 }
        XCTAssertTrue(browser.offersReading)

        await browser.checks.keep(PdfCheck(kind: .scan, read: [], unread: []), of: entry.url, project: entry.project)
        try await Task.sleep(for: .milliseconds(1500))
        XCTAssertEqual(browser.list.found, 1, "it came to no notes and stays")
        library.query.material = nil
        XCTAssertFalse(browser.offersReading)
        library.query.material = .readable
        try await ScanSupport.wait("chosen anew") { browser.list.found == 0 }
    }

    /// The row of a piece whose pages are with the scan server, and of one whose pages came back unread.
    func testTheRowSaysHowFarThePagesSentAre() {
        let text = UIText.of("ru")
        func row(_ step: PdfNotesReading.Step, sent: Int?) -> PolkaLibraryReading { PolkaLibraryReading.of(step, page: 1, count: 3, sent: sent, nil, text) }
        XCTAssertEqual(row(.reading, sent: 33), PolkaLibraryReading(words: "Распознаётся · 33 %", offer: .cancel))
        XCTAssertEqual(row(.reading, sent: nil), PolkaLibraryReading(words: text.format("polkaLibrary.reading.page", "1", "3"), offer: .cancel))
        XCTAssertEqual(row(.unsent(.noneRead), sent: nil), PolkaLibraryReading(words: "Распознавание не удалось"))
    }

    /// PD-21, PD-22, and a PDF of words alone.
    func testThePanelNamesThePagesAndTheReason() {
        let text = UIText.of("ru")
        func unread(_ reason: String, _ pages: Int...) -> [PdfCheck.Unread] { pages.map { PdfCheck.Unread(page: $0, reason: reason) } }
        let part = PdfCheck(kind: .part, read: [1, 2, 3], unread: unread("image", 4, 5))
        XCTAssertEqual(PolkaPdfNotesWords.offer(part, text), "iPad прочитает сам страницы 1–3, сеть не нужна. Страницы 4 и 5 сняты сканером, их может прочитать сервер.")
        XCTAssertEqual(PolkaPdfNotesWords.left(part, text), "На страницах 4 и 5 в нотах останется картинка из PDF, звук их пропустит.")
        XCTAssertEqual(PolkaPdfNotesWords.button(part, text), "Прочитать 3 страницы")
        let one = PdfCheck(kind: .part, read: [2], unread: unread("font", 1))
        XCTAssertEqual(PolkaPdfNotesWords.offer(one, text), "iPad прочитает сам страницу 2, сеть не нужна. Ноты на странице 1 записаны способом, которого iPad не знает.")
        XCTAssertEqual(PolkaPdfNotesWords.button(one, text), "Прочитать 1 страницу")
        XCTAssertEqual(PolkaPdfNotesWords.button(whole, text), "Прочитать ноты")
        XCTAssertNil(PolkaPdfNotesWords.left(whole, text))
        XCTAssertEqual(PolkaPdfNotesWords.named([1, 2, 3, 5, 7, 8], text), "1–3, 5, 7 и 8")
        XCTAssertEqual(PolkaPdfNotesWords.refusal(PdfCheck(kind: .text, read: [], unread: []), text), "В этом PDF только текст, нот на страницах нет.")
    }
}
