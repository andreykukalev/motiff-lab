import XCTest
@testable import MotiffLab

/// «Мои наблюдения» of the library (brief 4.14.9; canvas B-155): the observations' file beside the project files
/// (`ObservationsRecord`), written only with music-core's answers and never over a file that cannot be read; the
/// section's model, where a deletion is taken back whole and words that were not kept stay; and the days shown.
@MainActor
final class PolkaLibraryObservationsTests: XCTestCase {
    private var folder: URL!
    private var url: URL { folder.appendingPathComponent(ObservationsRecord.fileName) }

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func model() -> PolkaLibraryObservationsModel {
        let folder = folder!
        return PolkaLibraryObservationsModel(text: UIText.of("ru"), record: { ObservationsRecord(folder: folder) })
    }

    private func texts(_ model: PolkaLibraryObservationsModel) -> [String]? {
        if case .list(let observations, _) = model.shown { return observations.map(\.text) }
        return nil
    }

    private func write(_ words: String, in model: PolkaLibraryObservationsModel) async {
        model.writing = .new(byVoice: false)
        let saved = await model.save(words)
        XCTAssertTrue(saved, words)
    }

    // MARK: - The file

    func off_testReadingMakesNoFileAndTheFirstObservationMakesIt() async throws {
        let record = ObservationsRecord(folder: folder)
        let none = await record.observations()
        XCTAssertEqual(none?.observations, [])
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))

        let added = await record.add("  Секста вверх светлее  ")
        XCTAssertEqual(added?.observations.map(\.text), ["Секста вверх светлее"], "the words as music-core keeps them")

        let read = await record.observations()
        XCTAssertEqual(read?.observations, added?.observations)
        XCTAssertEqual(read?.readOnly, false)
        XCTAssertNotNil(VersionEntry.date(added?.added.createdAt), "the day can be shown")
    }

    func off_testAFileThatCannotBeReadIsNeverWrittenOver() async throws {
        let damaged = Data([0xFF, 0xFE, 0x00])
        try damaged.write(to: url)
        let library = model()

        await library.load()
        XCTAssertEqual(library.shown, .unreadable)
        let added = await ObservationsRecord(folder: folder).add("Слова")
        XCTAssertNil(added)
        XCTAssertEqual(try Data(contentsOf: url), damaged)
    }

    func off_testALaterBuildsObservationsAreShownAndNeverChanged() async throws {
        let later = #"{"format": "motiff-lab-observations", "version": 2, "minReader": 1, "observations": [{"id": "obs_1", "text": "Из будущего", "createdAt": "2027-01-02T10:00:00+00:00", "updatedAt": "2027-01-02T10:00:00+00:00"}]}"#
        try Data(later.utf8).write(to: url)
        let library = model()

        await library.load()
        guard case .list(let observations, let readOnly) = library.shown else { return XCTFail("not shown: \(library.shown)") }
        XCTAssertEqual(observations.map(\.text), ["Из будущего"])
        XCTAssertTrue(readOnly)
        let edited = await ObservationsRecord(folder: folder).edit("obs_1", "Иначе")
        XCTAssertNil(edited)
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), later)
    }

    /// Two edits that overlap both stay: the one that finds the file written meanwhile is made again over it.
    func off_testAnObservationWrittenMeanwhileIsNotLost() async throws {
        let folder = folder!
        var record = ObservationsRecord(folder: folder)
        var first = true
        record.core = { call, fields in
            let answer = await PieceCore.answer(call, fields)
            if first {
                first = false
                _ = await ObservationsRecord(folder: folder).add("Записано тем временем")
            }
            return answer
        }

        let list = await record.add("Моё")
        XCTAssertEqual(list?.added.text, "Моё")

        XCTAssertEqual(Set((list?.observations ?? []).map(\.text)), ["Записано тем временем", "Моё"])
    }

    // MARK: - The section

    func off_testWritesChangesAndListsTheLatestFirst() async throws {
        let library = model()
        await library.load()
        await write("Первое", in: library)
        await write("Второе", in: library)
        XCTAssertNil(library.writing, "the dialog closes once the words are kept")
        XCTAssertEqual(texts(library), ["Второе", "Первое"])

        guard case .list(let observations, _) = library.shown, let first = observations.last else { return XCTFail("not shown") }
        library.writing = .edit(first)
        let saved = await library.save("Первое, иначе")
        XCTAssertTrue(saved)
        XCTAssertEqual(texts(library), ["Второе", "Первое, иначе"], "an edit keeps its place")
    }

    func off_testADeletedObservationIsPutBackWhereItWas() async throws {
        let library = model()
        await write("Первое", in: library)
        await write("Второе", in: library)
        guard case .list(let observations, _) = library.shown, let first = observations.last else { return XCTFail("not shown") }

        await library.delete(first)
        XCTAssertEqual(texts(library), ["Второе"])
        let notice = try XCTUnwrap(library.told.notice)
        XCTAssertEqual(notice.text, "Наблюдение удалено")
        XCTAssertTrue(library.bringsBack(notice.id))

        await library.bringBack()
        XCTAssertEqual(library.shown, .list(observations, readOnly: false), "whole, in its place")
        let back = try XCTUnwrap(library.told.notice)
        XCTAssertFalse(library.bringsBack(back.id), "«Вернуть» is offered once")
    }

    func off_testWordsThatWereNotKeptLeaveTheDialogOpen() async throws {
        let library = model()
        await library.load()
        try Data([0xFF]).write(to: url)
        library.writing = .new(byVoice: false)

        let saved = await library.save("Слова")

        XCTAssertFalse(saved)
        XCTAssertEqual(library.writing, .new(byVoice: false))
    }

    /// E-observations-8: the app ended, or a piece opened, while the dialog was open: a new model has its words.
    func off_testWordsLeftUnsavedAreThereAgainUntilSavedOrDropped() async throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "ObservationDraftTests"))
        defaults.removePersistentDomain(forName: "ObservationDraftTests")
        let folder = folder!
        func opened() async -> PolkaLibraryObservationsModel {
            let model = PolkaLibraryObservationsModel(text: UIText.of("ru"), defaults: defaults, record: { ObservationsRecord(folder: folder) })
            await model.load()
            return model
        }
        var library = await opened()
        library.writing = .new(byVoice: true)
        library.keep("Секста вверх")

        library = await opened()
        XCTAssertEqual(library.writing, .new(byVoice: false), "it does not listen by itself")
        XCTAssertEqual(library.unsaved, "Секста вверх")
        let saved = await library.save("Секста вверх светлее")
        XCTAssertTrue(saved)
        library = await opened()
        XCTAssertNil(library.writing, "saved")

        guard case .list(let observations, _) = library.shown, let first = observations.first else { return XCTFail("not shown") }
        library.writing = .edit(first)
        library.keep("Секста вверх темнее")
        library = await opened()
        XCTAssertEqual(library.writing, .edit(first))
        XCTAssertEqual(library.unsaved, "Секста вверх темнее")
        library.keep(first.text)
        library = await opened()
        XCTAssertNil(library.writing, "nothing changed")

        library.writing = .new(byVoice: false)
        library.keep("Лишнее")
        library.close()
        library = await opened()
        XCTAssertNil(library.writing, "«Отмена» drops the words")
        XCTAssertNil(library.unsaved)
    }

    func off_testOnlyWordsCanBeWritten() {
        XCTAssertFalse(OwnObservation.writes(" \n\t"))
        XCTAssertTrue(OwnObservation.writes(" а "))
    }

    // MARK: - What is shown

    func off_testTheDayHasItsYearOnlyInAnotherYear() throws {
        let zone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let now = try XCTUnwrap(VersionEntry.date("2026-12-22T10:00:00Z"))
        func day(_ at: String, _ language: String = "ru") -> String? {
            PolkaLibraryObservations.day(at, language: language, now: now, zone: zone)
        }
        XCTAssertEqual(day("2026-12-05T14:05:11.1234567+00:00"), "5 декабря")
        XCTAssertEqual(day("2026-12-05T14:05:11.1234567+00:00", "en"), "December 5")
        let before = try XCTUnwrap(day("2025-12-05T14:05:11+00:00"))
        XCTAssertTrue(before.hasPrefix("5 декабря 2025"), before)
        XCTAssertNil(day("вчера"))
    }

    /// Every reason the microphone cannot hear is said in words of its own, in both languages.
    func off_testEveryDictationProblemHasItsWords() {
        for problem in [DictationFlow.Problem.notOnDevice, .denied, .restricted, .failed] {
            let key = PolkaDictationLine.words(of: problem)
            for language in ["ru", "en"] { XCTAssertNotEqual(UIText.of(language)[key], key) }
        }
    }

    func off_testTheSectionIsNotAListOfPieces() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "PolkaLibraryObservationsTests"))
        defaults.removePersistentDomain(forName: "PolkaLibraryObservationsTests")
        let folder = folder!
        let library = LibraryModel(language: "ru", folder: { folder }, defaults: defaults)
        let browser = PolkaLibraryBrowser(library: library, defaults: defaults)
        browser.showTag("барокко")
        XCTAssertTrue(browser.listsPieces)
        XCTAssertEqual(browser.onlyTag, "барокко")
        browser.choose(true)

        browser.showObservations()

        XCTAssertTrue(browser.observationsShown)
        XCTAssertFalse(browser.listsPieces, "no search, filters or count over it")
        XCTAssertNil(browser.onlyTag, "only one section is marked in the column")
        XCTAssertNil(browser.chosen)
    }
}
