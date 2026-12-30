import XCTest

@testable import MotiffLab

/// The musician's takes (2.0 stage 3, `Platform/TakesStore.swift`, `Workspace/PolkaPiece/PolkaTakes.swift`; brief 4.9.6;
/// canvas O-03): kept on this iPad by piece and by the stretch played, read at that stretch and at every place that
/// holds it whole, the newest first, deleted one at a time or with their piece; and how a take's row says when it was
/// recorded. How a place's takes are grouped and captioned: PolkaTakeGroupsTests.
final class TakesStoreTests: XCTestCase {
    private var root: URL!
    private var store: TakesStore!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("TakesStoreTests-\(UUID().uuidString)", isDirectory: true)
        store = TakesStore(root: root)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    /// A sound file as the recorder leaves one in the temporary folder.
    private func recorded() throws -> URL {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension("m4a")
        try Data([1, 2, 3]).write(to: file)
        return file
    }

    private func date(_ text: String) throws -> Date {
        try XCTUnwrap(ISO8601DateFormatter().date(from: text))
    }

    func testATakeIsKeptWithItsSoundAtItsPlaceAndReadNewestFirst() throws {
        let earlier = try XCTUnwrap(store.add(recorded(), to: "elise", place: 960..<2400, milliseconds: 12_000, recorded: date("2026-12-19T22:10:00Z")))
        let later = try XCTUnwrap(store.add(recorded(), to: "elise", place: 960..<2400, milliseconds: 11_000, recorded: date("2026-12-22T00:41:00Z")))
        let elsewhere = try XCTUnwrap(store.add(recorded(), to: "elise", place: 2400..<4800, milliseconds: 9000, recorded: date("2026-12-21T10:00:00Z")))
        XCTAssertEqual(store.takes(of: "elise", within: 960..<2400).map(\.id), [later.id, earlier.id], "the newest first (O-03)")
        XCTAssertEqual(store.takes(of: "elise", within: 2400..<4800), [elsewhere])
        XCTAssertEqual(store.takes(of: "elise", within: 0..<960), [], "another place has none")
        XCTAssertEqual(store.takes(of: "other", within: 960..<2400), [], "another piece has none")
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.sound(of: later, in: "elise").path), "the sound moved beside the list")
        XCTAssertEqual(later.milliseconds, 11_000)
    }

    /// A take begun while the metronome clicked keeps what it clicked (brief 4.9.6; B-48), so the click can be heard
    /// again: «Слышать щелчок» is off until turned on, kept with the take, and a take without the metronome has none.
    func testATakeKeepsTheMetronomeItWasRecordedWithAndWhetherItsClickIsHeard() throws {
        let click = TakeClick((bpm: 72, beats: 3, pattern: ClickPattern(what: .halves, silence: true, clickBars: 2, silentBars: 1), seconds: 1.25))
        let with = try XCTUnwrap(store.add(recorded(), to: "elise", place: 960..<2400, milliseconds: 9000, click: click))
        let without = try XCTUnwrap(store.add(recorded(), to: "elise", place: 960..<2400, milliseconds: 9000))
        XCTAssertEqual(with.click, TakeClick(bpm: 72, beats: 3, pattern: "halves,2,1,1", offset: 1250))
        XCTAssertEqual(with.click?.clickPattern, ClickPattern(what: .halves, silence: true, clickBars: 2, silentBars: 1))
        XCTAssertEqual(with.click?.heard, false)
        XCTAssertNil(without.click)
        store.hearClick(true, of: with, in: "elise")
        store.hearClick(true, of: without, in: "elise")
        let kept = store.takes(of: "elise")
        XCTAssertEqual(kept.first { $0.id == with.id }?.click?.heard, true)
        XCTAssertEqual(kept.first { $0.id == with.id }?.click?.seconds, 1.25)
        XCTAssertNil(kept.first { $0.id == without.id }?.click, "no click to hear for a take recorded without the metronome")
    }

    /// A list of takes kept before a take had its metronome is read as it was.
    func testATakeKeptBeforeTheMetronomeIsReadWithNone() throws {
        let folder = store.folder(of: "elise")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(#"[{"id":"a","onset":960,"end":2400,"recorded":"2026-12-22T00:41:00Z","milliseconds":9000}]"#.utf8)
            .write(to: folder.appendingPathComponent("index.json"))
        XCTAssertEqual(store.takes(of: "elise").map(\.id), ["a"])
        XCTAssertNil(store.takes(of: "elise").first?.click)
    }

    /// The click heard again starts where in the metronome's bars the take began: the clock set there reads the same.
    func testATakesClickStartsWhereInItsBarsTheTakeBegan() {
        let clock = ClickClock()
        var bar = ClickBar()
        bar.parts = 2
        bar.levels = [3, 1, 2, 1, 2, 1]
        clock.start(bar, bpm: 120, at: 1.3)
        XCTAssertEqual(clock.seconds, 1.3, accuracy: 0.0001)
        // At 120 a beat is half a second and a place a quarter: 1.3 s is in the sixth place, the third beat.
        XCTAssertEqual(clock.beat, 2)
        clock.stop()
        XCTAssertEqual(clock.beat, -1)
    }

    /// Andrei's answer 1 of 22.12 (kit rules 108, «Записи себя»): a place shows its own takes and those of every
    /// stretch that lies whole inside it, never one that only starts with it or reaches past it.
    func testATakeShowsAtItsStretchAndAtEveryPlaceThatHoldsItWhole() throws {
        let phrase = try XCTUnwrap(store.add(recorded(), to: "elise", place: 960..<2400, milliseconds: 5000, recorded: date("2026-12-22T10:00:00Z")))
        let first = try XCTUnwrap(store.add(recorded(), to: "elise", place: 960..<1440, milliseconds: 5000, recorded: date("2026-12-21T10:00:00Z")))
        let second = try XCTUnwrap(store.add(recorded(), to: "elise", place: 1440..<2400, milliseconds: 5000, recorded: date("2026-12-20T10:00:00Z")))
        XCTAssertEqual(store.takes(of: "elise", within: 960..<2400), [phrase, first, second], "the phrase: its own and both parts'")
        XCTAssertEqual(store.takes(of: "elise", within: 960..<1440), [first], "a part: only its own, not the phrase's that starts with it")
        XCTAssertEqual(store.takes(of: "elise", within: 1440..<2400), [second])
        XCTAssertEqual(store.takes(of: "elise", within: 0..<4800).count, 3, "a wider place holds them all")
        XCTAssertEqual(store.takes(of: "elise", within: 1200..<2400), [second], "a take that starts before the place is not inside it")
    }

    /// Brief 4.9.6 («прежний дубль той же фразы»; the rule 19 audit, row 4): «Новый и прежний подряд» plays the newest
    /// two takes of the place's own stretch; a take of another stretch that starts at the same tick is never one of them.
    func testNewAndPreviousAreTheNewestTwoTakesOfThePlacesOwnStretch() throws {
        func take(_ id: String, end: Int, _ recorded: String) throws -> Take {
            Take(id: id, onset: 960, end: end, recorded: try date(recorded), milliseconds: 5000)
        }
        let listed = [try take("new", end: 2400, "2026-12-22T10:00:00Z"), try take("part", end: 1440, "2026-12-21T10:00:00Z"),
                      try take("previous", end: 2400, "2026-12-20T10:00:00Z"), try take("older", end: 2400, "2026-12-19T10:00:00Z")]
        XCTAssertEqual(PolkaTakes.newAndPrevious(of: listed, at: 960..<2400)?.map(\.id), ["new", "previous"], "the part's take between them is left out")
        XCTAssertNil(PolkaTakes.newAndPrevious(of: listed, at: 960..<1440), "the part has one take of its own")
        XCTAssertNil(PolkaTakes.newAndPrevious(of: listed, at: 960..<4800), "a wider place lists them inside it, none is of its stretch")
        XCTAssertNil(PolkaTakes.newAndPrevious(of: listed, at: nil), "no place")
    }

    func testDeletingATakeRemovesItsSoundAndLeavesTheOthers() throws {
        let one = try XCTUnwrap(store.add(recorded(), to: "elise", place: 0..<960, milliseconds: 1000, recorded: date("2026-12-20T10:00:00Z")))
        let two = try XCTUnwrap(store.add(recorded(), to: "elise", place: 0..<960, milliseconds: 2000, recorded: date("2026-12-21T10:00:00Z")))
        store.remove(one, from: "elise")
        XCTAssertEqual(store.takes(of: "elise"), [two])
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.sound(of: one, in: "elise").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.sound(of: two, in: "elise").path))
    }

    func testADeletedPiecesTakesAllGoAndOtherPiecesStay() throws {
        _ = try XCTUnwrap(store.add(recorded(), to: "elise", place: 0..<960, milliseconds: 1000))
        let kept = try XCTUnwrap(store.add(recorded(), to: "minuet", place: 0..<960, milliseconds: 1000))
        _ = try XCTUnwrap(store.add(recorded(), to: TakesStore.pdf("elise"), place: 0..<1, milliseconds: 1000))
        XCTAssertEqual(store.takes(of: "elise").count, 1, "those over its PDF are apart")
        store.removeAll(of: "elise")
        XCTAssertEqual(store.takes(of: TakesStore.pdf("elise")), [], "and go with it")
        XCTAssertEqual(store.takes(of: "elise"), [])
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.folder(of: "elise").path))
        XCTAssertEqual(store.takes(of: "minuet"), [kept])
    }

    func testASoundThatIsNotThereKeepsNoTake() {
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).m4a")
        XCTAssertNil(store.add(missing, to: "elise", place: 0..<960, milliseconds: 1000))
        XCTAssertEqual(store.takes(of: "elise"), [])
    }

    func testAPlaceIsKeptInWholeTicks() {
        let place = ScoreSelection(onset: 959.6, end: 2400.2, firstBar: 2, lastBar: 3)
        XCTAssertEqual(PolkaTakes.ticks(of: place), 960..<2400)
    }

    func testARowSaysTodayYesterdayOrTheDayWithTheTime() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let now = try date("2026-12-22T09:00:00Z")
        let russian = UIText(language: "ru")
        XCTAssertEqual(PolkaTakes.when(try date("2026-12-22T00:41:00Z"), now: now, calendar: calendar, russian), "Сегодня, 00:41")
        XCTAssertEqual(PolkaTakes.when(try date("2026-12-21T21:15:00Z"), now: now, calendar: calendar, russian), "Вчера, 21:15")
        XCTAssertEqual(PolkaTakes.when(try date("2026-12-19T22:10:00Z"), now: now, calendar: calendar, russian), "19 дек., 22:10")
        XCTAssertEqual(PolkaTakes.when(try date("2026-12-22T00:41:00Z"), now: now, calendar: calendar, UIText(language: "en")), "Today, 00:41")
    }
}
