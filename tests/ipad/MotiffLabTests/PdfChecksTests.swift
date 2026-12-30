import Combine
import XCTest
@testable import MotiffLab

/// The PDFs without notes checked in the background (#1428; canvas L2-07 to L2-11): what is said of each, the list
/// «Материалы», the order of the checks, what is kept by the PDF's content and what is checked again. The PDFs are the
/// vector reader's own fixtures, in the public domain, and pages drawn here.
@MainActor
final class PdfChecksTests: XCTestCase {
    private var folder: URL!
    private var defaults: UserDefaults!
    private var library: LibraryModel!
    private let russian = UIText.of("ru")

    override func setUp() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("checks-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("Library"), withIntermediateDirectories: true)
        self.folder = folder
        defaults = try XCTUnwrap(UserDefaults(suiteName: "PdfChecksTests"))
        defaults.removePersistentDomain(forName: "PdfChecksTests")
        library = LibraryModel(language: "ru", folder: { folder.appendingPathComponent("Library") }, defaults: defaults)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
        defaults.removePersistentDomain(forName: "PdfChecksTests")
    }

    private var file: PdfCheckFile { PdfCheckFile(url: folder.appendingPathComponent("Support/PdfChecks.json")) }

    private func fixture(_ name: String) throws -> Data {
        try Data(contentsOf: ScanSupport.promenade.deletingLastPathComponent().appendingPathComponent(name))
    }

    /// A PDF of one page, or of as many the same, a picture over the whole of it or only words.
    private func page(picture: Bool, times: Int = 1) -> Data {
        let photo = UIGraphicsImageRenderer(size: CGSize(width: 60, height: 85)).image { UIColor.gray.setFill(); $0.fill(CGRect(x: 0, y: 0, width: 60, height: 85)) }
        return UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 595, height: 842)).pdfData { context in
            for _ in 0..<times {
                context.beginPage()
                if picture {
                    photo.draw(in: CGRect(x: 0, y: 0, width: 595, height: 842))
                } else {
                    ("Мелизмы: таблица" as NSString).draw(at: CGPoint(x: 80, y: 80), withAttributes: [.font: UIFont.systemFont(ofSize: 20)])
                }
            }
        }
    }

    /// The PDF added to the library as a piece of its own and left; its file.
    @discardableResult
    private func add(_ pdf: Data, _ name: String) async throws -> URL {
        let picked = folder.appendingPathComponent(name)
        try pdf.write(to: picked)
        await library.open(.success(picked))
        let piece = try XCTUnwrap(library.piece)
        let kept = try XCTUnwrap(piece.file)
        library.piece = nil
        _ = await MusicCore.run { MusicCore.close(piece: piece.id) }
        await library.reload()
        return kept
    }

    private func entry(_ file: URL) throws -> LibraryEntry {
        try XCTUnwrap(library.entries.first { $0.url.lastPathComponent == file.lastPathComponent })
    }

    private func words(_ checks: PdfChecks, _ file: URL) throws -> String? {
        PolkaLibraryPdfWords.of(checks.marks.of(try entry(file)), russian)
    }

    // MARK: - The words

    func testTheWordsSayWhatTheIpadReads() {
        func words(_ kind: PdfCheck.Kind, read: Int = 0, unread: Int = 0) -> String? {
            let check = PdfCheck(kind: kind, read: Array(1...max(1, read)).prefix(read).map { $0 }, unread: (0..<unread).map { PdfCheck.Unread(page: 100 + $0, reason: "image") })
            return PolkaLibraryPdfWords.of(.checked(check), russian)
        }
        XCTAssertEqual(words(.whole, read: 4), "iPad прочитает ноты")
        XCTAssertEqual(words(.part, read: 1, unread: 2), "iPad прочитает 1 страницу из 3")
        XCTAssertEqual(words(.part, read: 2, unread: 2), "iPad прочитает 2 страницы из 4")
        XCTAssertEqual(words(.part, read: 5, unread: 1), "iPad прочитает 5 страниц из 6")
        XCTAssertEqual([words(.scan, unread: 1), words(.unreadable, unread: 1), words(.text)], ["скан", "ноты не прочитать", "только текст"])
        XCTAssertEqual(PolkaLibraryPdfWords.of(.away, russian), "нет на этом iPad")
        XCTAssertNil(PolkaLibraryPdfWords.of(nil, russian), "not checked yet")
        XCTAssertEqual(LibrarySource.cardWords([.pdf, .marks], pdf: "скан", russian), "PDF, скан, Пометки")
    }

    // MARK: - The list «Материалы»

    func testTheMaterialsNarrowToWhatTheChecksSay() {
        func piece(_ title: String, _ content: String?) -> LibraryEntry {
            var entry = LibraryEntry(url: URL(fileURLWithPath: "/p/\(title).motiff.json"), title: title, composer: nil, tags: [], modified: .now)
            entry.withoutNotes = content != nil
            entry.pdf = content.map { LibraryPdf(content: $0, isAway: false) }
            return entry
        }
        var photos = piece("Думка", nil)
        photos.withoutNotes = true
        let shelf = [piece("Ария", "whole"), piece("Вальс", "scan"), piece("Грёзы", "new"), photos]
        func kept(_ kind: PdfCheck.Kind) -> KeptPdfCheck { KeptPdfCheck(engine: "vector 6", check: PdfCheck(kind: kind, read: [], unread: [])) }
        var marks = PdfMarks(kept: ["whole": kept(.whole), "scan": kept(.scan)])
        func list(_ material: LibraryMaterial, search: String = "") -> (titles: [String], line: String, empty: Bool) {
            let query = LibraryQuery(search: search, material: material)
            let list = PolkaLibraryList.of(shelf, query, pdfs: marks, locale: Locale(identifier: "ru"), now: .now, calendar: .current)
            return (list.groups.flatMap(\.pieces).map(\.title), PolkaLibraryFoundWords.line(list, query, russian), list.isEmptyForGood)
        }
        XCTAssertEqual(list(.onlyPdf).titles, ["Ария", "Вальс", "Грёзы"])
        XCTAssertEqual(list(.onlyPdf).line, "3 из 4, проверено 2")
        XCTAssertEqual(list(.readable).titles, ["Ария"])
        XCTAssertEqual(list(.readable).line, "1 из 4, проверено 2")
        XCTAssertEqual(list(.readable, search: "грёзы").line, "0 из 4, проверено 0", "it may still be found")
        XCTAssertFalse(list(.readable, search: "грёзы").empty)
        XCTAssertTrue(list(.readable, search: "вальс").empty, "checked, and the iPad does not read it")
        XCTAssertTrue(list(.readable, search: "думка").empty, "photos of pages are no PDF and wait for no check")
        XCTAssertEqual(list(.onlyPdf, search: "ари").line, "1 из 4, проверены все. Найдено по названию, материалы: только PDF.")
        marks.kept["new"] = kept(.part)
        XCTAssertEqual(list(.readable).titles, ["Ария", "Грёзы"])
        XCTAssertEqual(list(.readable).line, "2 из 4, проверены все")
    }

    // MARK: - The checks

    /// Each file gets its words by itself, by its content, and has them at once when the app starts again.
    func testEachPdfIsCheckedOnceAndItsWordsAreKept() async throws {
        let elise = try await add(fixture("fur-elise-a4.pdf"), "Elise.pdf")
        let scan = try await add(page(picture: true), "Photo.pdf")
        let table = try await add(page(picture: false), "Table.pdf")
        let checks = PdfChecks(library: library, file: file)
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertNil(try words(checks, elise), "it rests until the library shows")

        checks.isResting = false
        try await ScanSupport.wait("the PDFs checked", seconds: 60) { checks.marks.kept.count == 3 }
        XCTAssertEqual([try words(checks, elise), try words(checks, scan), try words(checks, table)], ["iPad прочитает ноты", "скан", "только текст"])

        try await ScanSupport.wait("the checks kept") { self.file.read().count == 3 }
        let again = PdfChecks(library: library, file: file)
        XCTAssertEqual(try words(again, elise), "iPad прочитает ноты", "there before anything is checked")
        let copy = try await add(fixture("fur-elise-a4.pdf"), "Another name.pdf")
        XCTAssertEqual(try words(again, copy), "iPad прочитает ноты", "the same file under another name")
    }

    /// A reader that has learned something checks again what the one before did not read whole.
    func testANewReaderChecksAgainWhatWasNotReadWhole() async throws {
        let elise = try await add(fixture("fur-elise-a4.pdf"), "Elise.pdf")
        let promenade = try await add(fixture("promenade-a4.pdf"), "Promenade.pdf")
        let content = try [elise, promenade].map { try XCTUnwrap(entry($0).pdf?.content) }
        let whole = KeptPdfCheck(engine: "vector 1", check: PdfCheck(kind: .whole, read: [1], unread: []))
        let not = KeptPdfCheck(engine: "vector 1", check: PdfCheck(kind: .unreadable, read: [], unread: [PdfCheck.Unread(page: 1, reason: "font")]))
        await file.write([content[0]: whole, content[1]: not])

        let checks = PdfChecks(library: library, file: file)
        XCTAssertEqual(try words(checks, promenade), "ноты не прочитать", "the words before stay until the new ones come")
        checks.isResting = false
        try await ScanSupport.wait("checked again", seconds: 60) { checks.marks.kept[content[1]]?.check.kind == .whole }
        XCTAssertEqual(checks.marks.kept[content[0]], whole)
    }

    /// A piece of an old build keeps no fingerprint of its PDF: it is checked all the same, once.
    func testAPdfWithoutAFingerprintIsCheckedToo() async throws {
        let url = try entry(try await add(page(picture: true), "Old.pdf")).url
        let text = try String(contentsOf: url, encoding: .utf8)
        let old = text.replacingOccurrences(of: #",\s*"sha256"\s*:\s*"[^"]*""#, with: "", options: .regularExpression)
        XCTAssertNotEqual(old, text)
        try Data(old.utf8).write(to: url)
        await library.reload()
        let content = try XCTUnwrap(entry(url).pdf?.content)
        XCTAssertTrue(content.hasPrefix("piece:"), content)

        let checks = PdfChecks(library: library, file: file)
        checks.isResting = false
        try await ScanSupport.wait("the PDF checked", seconds: 60) { checks.marks.kept[content] != nil }
        XCTAssertEqual(try words(checks, url), "скан")
    }

    /// E-polka-library-18: a piece opened meanwhile stops the check between two pages, and it is made once the library shows.
    func testTheCheckRestsWhileAPieceIsOpened() async throws {
        let book = try await add(page(picture: true, times: 200), "Book.pdf")
        let checks = PdfChecks(library: library, file: file)
        checks.isResting = false
        try await Task.sleep(for: .milliseconds(50))
        checks.isResting = true
        try await Task.sleep(for: .milliseconds(500))
        XCTAssertNil(try words(checks, book), "left where it was")

        checks.isResting = false
        try await ScanSupport.wait("the PDF checked", seconds: 60) { !checks.marks.kept.isEmpty }
        XCTAssertEqual(try words(checks, book), "скан")
    }

    /// The piece just added first, then the row in view, then the rest.
    func testWhatWasAddedAndWhatIsInViewComeFirst() async throws {
        try await add(page(picture: true), "A.pdf")
        let seen = try await add(page(picture: false), "B.pdf")
        let checks = PdfChecks(library: library, file: file)
        let added = try await add(fixture("promenade-a4.pdf"), "C.pdf")
        checks.row(of: try entry(seen).url, inView: true)
        var order: [String] = []
        let watching = checks.$marks.sink { marks in order += marks.kept.keys.filter { !order.contains($0) } }
        defer { watching.cancel() }

        checks.isResting = false
        try await ScanSupport.wait("the PDFs checked", seconds: 60) { checks.marks.kept.count == 3 }
        XCTAssertEqual(order.prefix(2).map { $0 }, [try entry(added).pdf?.content, try entry(seen).pdf?.content])
    }

    /// A PDF kept in the musician's folder is read there; one that has gone from it is said not to be here.
    func testAPdfThatIsNotOnTheIpadSaysSo() async throws {
        let pdf = page(picture: true)
        let music = folder.appendingPathComponent("Music", isDirectory: true)
        try FileManager.default.createDirectory(at: music, withIntermediateDirectories: true)
        try pdf.write(to: music.appendingPathComponent("Waltz.pdf"))
        let (links, records) = (folder.appendingPathComponent("Links"), folder.appendingPathComponent("Records"))
        ImportFolders.keep(ImportFolder(id: "f1", name: "Music", provider: nil, bookmark: try FolderAccess.bookmark(of: music), addedAt: Date()), in: records)
        let made = await LibraryLink.create(fileName: "Waltz.pdf", folder: "", sha256: CloudSync.hash(pdf), bytes: Int64(pdf.count), pages: 1)
        let url = folder.appendingPathComponent("Library/Waltz.motiff.json")
        try Data(try XCTUnwrap(made).utf8).write(to: url)
        await library.reload()
        XCTAssertEqual(try entry(url).pdf?.isAway, true, "no link leads to it from the app's own store")

        let read = await PieceSummary.read(url)
        let summary = try XCTUnwrap(read)
        let link = OriginalLink(bookmark: Data(), fileName: "Waltz.pdf", sha256: CloudSync.hash(pdf), linkedAt: Date(), folderId: "f1", path: "Waltz.pdf")
        OriginalLinks.save(link, project: try XCTUnwrap(summary.id), original: OriginalEntry.documentId, in: links)
        XCTAssertEqual(LibraryPdf.of(summary, links: links), LibraryPdf(content: CloudSync.hash(pdf), isAway: false))
        let here = await AwayPdf.read(url, summary, links: links, folders: records, reading: LinkedFile.readHere)
        XCTAssertEqual(try here.get().data, pdf)

        try FileManager.default.removeItem(at: music.appendingPathComponent("Waltz.pdf"))
        let gone = await AwayPdf.read(url, summary, links: links, folders: records, reading: LinkedFile.readHere)
        XCTAssertThrowsError(try gone.get()) { XCTAssertEqual($0 as? AwayReason, .missing) }
        let checks = PdfChecks(library: library, file: file)
        XCTAssertEqual(try words(checks, url), "нет на этом iPad")
    }
}
