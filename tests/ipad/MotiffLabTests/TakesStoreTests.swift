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
        XCTAssertEqual(PolkaTakes.shown(store.takes(of: "elise"), at: 960..<2400).map(\.id), [later.id, earlier.id], "the newest first (O-03)")
        XCTAssertEqual(PolkaTakes.shown(store.takes(of: "elise"), at: 2400..<4800), [elsewhere])
        XCTAssertEqual(PolkaTakes.shown(store.takes(of: "elise"), at: 0..<960), [], "another place has none")
        XCTAssertEqual(PolkaTakes.shown(store.takes(of: "other"), at: 960..<2400), [], "another piece has none")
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
        XCTAssertEqual(PolkaTakes.shown(store.takes(of: "elise"), at: 960..<2400), [phrase, first, second], "the phrase: its own and both parts'")
        XCTAssertEqual(PolkaTakes.shown(store.takes(of: "elise"), at: 960..<1440), [first], "a part: only its own, not the phrase's that starts with it")
        XCTAssertEqual(PolkaTakes.shown(store.takes(of: "elise"), at: 1440..<2400), [second])
        XCTAssertEqual(PolkaTakes.shown(store.takes(of: "elise"), at: 0..<4800).count, 3, "a wider place holds them all")
        XCTAssertEqual(PolkaTakes.shown(store.takes(of: "elise"), at: 1200..<2400), [second], "a take that starts before the place is not inside it")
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

    /// «Вернуть» has the sound to bring back; it goes as the piece is opened again.
    func testATakeDeletedCanBePutBackUntilThePieceIsOpenedAgain() throws {
        let one = try XCTUnwrap(store.add(recorded(), to: "elise", place: 0..<960, milliseconds: 1000, recorded: date("2026-12-20T10:00:00Z")))
        let two = try XCTUnwrap(store.add(recorded(), to: "elise", place: 0..<960, milliseconds: 2000, recorded: date("2026-12-21T10:00:00Z")))
        store.remove(one, from: "elise")
        XCTAssertEqual(store.takes(of: "elise"), [two])
        store.putBack(one, in: "elise")
        XCTAssertEqual(store.takes(of: "elise"), [two, one], "as it was, its number too")
        store.remove(one, from: "elise")
        store.tidy("elise")
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.sound(of: one, in: "elise").path))
        store.putBack(one, in: "elise")
        XCTAssertEqual(store.takes(of: "elise"), [two], "there is no sound of it any more")
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.sound(of: two, in: "elise").path))
    }

    func testADeletedPiecesTakesAllGoAndOtherPiecesStay() throws {
        _ = try XCTUnwrap(store.add(recorded(), to: "elise", place: 0..<960, milliseconds: 1000))
        let kept = try XCTUnwrap(store.add(recorded(), to: "minuet", place: 0..<960, milliseconds: 1000))
        store.removeAll(of: "elise")
        XCTAssertEqual(store.takes(of: "elise"), [])
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.folder(of: "elise").path))
        XCTAssertEqual(store.takes(of: "minuet"), [kept])
    }

    /// #1471: the takes made over the PDF, apart until 1.34, and those of the notes are one list, each with its sound and its number.
    func testTheTakesOverThePdfJoinThoseOfTheNotes() throws {
        let notes = try XCTUnwrap(store.add(recorded(), to: "elise", place: 960..<2400, milliseconds: 1000, recorded: date("2026-12-21T10:00:00Z")))
        let apart = TakesStore.pdf("elise")
        let pages = try XCTUnwrap(store.add(recorded(), to: apart, place: 0..<1, milliseconds: 2000, recorded: date("2026-12-20T10:00:00Z")))
        store.tidy("elise")
        let listed = store.takes(of: "elise")
        XCTAssertEqual(listed.map(\.id), [notes.id, pages.id])
        XCTAssertEqual(Set(listed.compactMap(\.number)).count, 2)
        XCTAssertEqual(listed.last?.page, 0, "over the PDF, the page not known")
        XCTAssertEqual(PolkaTakes.shown(listed, at: 0..<9600), [notes], "it is of no place in the notes")
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.sound(of: pages, in: "elise").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.folder(of: apart).path))
        store.tidy("elise")
        XCTAssertEqual(store.takes(of: "elise"), listed, "once")
    }

    /// The sounds moved and the list could not be written: none of them is taken for a deleted take's, and the next opening finishes it.
    func testTakesHalfJoinedLoseNoSound() throws {
        let notes = try XCTUnwrap(store.add(recorded(), to: "elise", place: 960..<2400, milliseconds: 1000, recorded: date("2026-12-21T10:00:00Z")))
        let apart = TakesStore.pdf("elise")
        let one = try XCTUnwrap(store.add(recorded(), to: apart, place: 0..<1, milliseconds: 2000, recorded: date("2026-12-20T10:00:00Z")))
        let two = try XCTUnwrap(store.add(recorded(), to: apart, place: 0..<1, milliseconds: 2000, recorded: date("2026-12-19T10:00:00Z")))
        // One of the two cannot move: something stands at its place.
        let blocked = store.sound(of: one, in: "elise")
        try Data([9]).write(to: blocked)
        let moved = store.sound(of: two, in: "elise")
        try FileManager.default.moveItem(at: store.sound(of: two, in: apart), to: moved)
        store.tidy("elise")
        XCTAssertTrue(FileManager.default.fileExists(atPath: moved.path), "in no list yet, and not nobody's")
        try FileManager.default.removeItem(at: blocked)
        store.tidy("elise")
        XCTAssertEqual(store.takes(of: "elise").map(\.id), [notes.id, one.id, two.id])
        XCTAssertTrue(FileManager.default.fileExists(atPath: moved.path))
    }

    /// The piece opened anew, as its PDF alone, while another screen of it still records.
    func testATakeStillRecordedIsNotTakenForOneCutOff() throws {
        let take = Take(id: "on", onset: 0, end: 480, recorded: try date("2026-12-21T10:00:00Z"), milliseconds: 0, number: 1)
        try store.begin(take, in: "elise")
        try TakeSound.data([0.5, 0.5]).write(to: store.heard("on", in: "elise"))
        store.tidy("elise", recorded: { $0 == "on" })
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.heard("on", in: "elise").path))
        XCTAssertEqual(store.takes(of: "elise"), [])
    }

    /// A take is written as it is heard: whatever ended the app, it is in the list as the piece is opened again.
    func testATakeCutOffIsThereAsThePieceIsOpenedAgain() throws {
        let take = Take(id: "cut", onset: 960, end: 2400, recorded: try date("2026-12-21T10:00:00Z"), milliseconds: 0, number: 4)
        try store.begin(take, in: "elise")
        try TakeSound.data([Float](repeating: 0.25, count: Int(TakeSound.rate))).write(to: store.heard("cut", in: "elise"))
        XCTAssertEqual(store.takes(of: "elise"), [], "not a take yet")
        store.tidy("elise")
        let kept = try XCTUnwrap(store.takes(of: "elise").first)
        XCTAssertEqual([kept.id, String(kept.number ?? 0)], ["cut", "4"])
        XCTAssertEqual(kept.milliseconds, 1000, accuracy: 1)
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.sound(of: kept, in: "elise").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.heard("cut", in: "elise").path))
        XCTAssertEqual(store.finish(take, in: "elise"), kept, "ended again, it is as it is")
    }

    /// Only the count was heard before the app ended: nothing of it was a take.
    func testWhatWasOnlyCountedIsNoTake() throws {
        try FileManager.default.createDirectory(at: store.folder(of: "elise"), withIntermediateDirectories: true)
        try Data([1, 2]).write(to: store.heard("counted", in: "elise"))
        store.tidy("elise")
        XCTAssertEqual(store.takes(of: "elise"), [])
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.heard("counted", in: "elise").path))
    }

    /// The numbers stay with the takes: those kept before there were any go by the day, and a new one is after the last.
    func testTakesKeptWithoutNumbersAreNumberedByWhenTheyWereRecorded() throws {
        let folder = store.folder(of: "elise")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(#"[{"id":"b","onset":0,"end":480,"recorded":"2026-12-22T00:41:00Z","milliseconds":9000},{"id":"a","onset":0,"end":480,"recorded":"2026-12-20T00:41:00Z","milliseconds":9000}]"#.utf8)
            .write(to: folder.appendingPathComponent("index.json"))
        XCTAssertEqual(store.takes(of: "elise").map(\.number), [2, 1])
        let next = try XCTUnwrap(store.add(recorded(), to: "elise", place: 0..<480, milliseconds: 1000, recorded: date("2026-12-23T00:41:00Z")))
        XCTAssertEqual(next.number, 3)
        try store.remove(XCTUnwrap(store.takes(of: "elise").last), from: "elise")
        XCTAssertEqual(store.takes(of: "elise").map(\.number), [3, 2], "the others keep theirs")
    }

    /// A list that cannot be read is never written over, and no sound beside it goes.
    func testAListThatCannotBeReadLosesNothing() throws {
        let take = try XCTUnwrap(store.add(recorded(), to: "elise", place: 0..<960, milliseconds: 1000))
        let list = store.folder(of: "elise").appendingPathComponent("index.json"), broken = Data("[{".utf8)
        try broken.write(to: list)
        XCTAssertNil(store.add(try recorded(), to: "elise", place: 0..<960, milliseconds: 1000))
        store.remove(take, from: "elise")
        store.tidy("elise")
        XCTAssertEqual(try Data(contentsOf: list), broken)
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.sound(of: take, in: "elise").path))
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

    /// Canvas TL-02: «сегодня, 0:19»; an own mark of the metronome, and the stretch where it is not the chosen place's.
    func testATakesLineSaysTheDayAndHowLongItIs() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let now = try date("2026-12-22T09:00:00Z"), russian = UIText(language: "ru")
        var take = Take(id: "a", onset: 0, end: 480, recorded: try date("2026-12-22T00:41:00Z"), milliseconds: 19_000, number: 3)
        XCTAssertEqual(PolkaTakes.name(take, russian), "Дубль 3")
        XCTAssertEqual(PolkaTakes.told(take, stretch: nil, now: now, calendar: calendar, russian), "сегодня, 0:19")
        take.click = TakeClick(bpm: 72, beats: 3, pattern: "", offset: 0)
        XCTAssertEqual(PolkaTakes.told(take, stretch: "5–6", now: now, calendar: calendar, russian), "сегодня, 0:19 · с метрономом · 5–6")
        XCTAssertEqual(PolkaTakes.day(try date("2026-12-21T21:15:00Z"), now: now, calendar: calendar, russian), "вчера")
        XCTAssertEqual(PolkaTakes.day(try date("2026-12-19T21:15:00Z"), now: now, calendar: calendar, russian), "19 дек.")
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
