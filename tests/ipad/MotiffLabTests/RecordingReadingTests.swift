import XCTest

@testable import MotiffLab

/// A recording with the scan server (`RecordingReading`), and the stretches read as this iPad keeps them (`RecordingReads`; brief 4.12).
@MainActor
final class RecordingReadingTests: XCTestCase {
    private let account = Account(options: nil), text = UIText.of("en")
    private var root: URL!

    override func setUp() async throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("Reading-\(UUID().uuidString)", isDirectory: true)
        let folder = OriginalSounds.folder(project: "elise", in: root)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data([1]).write(to: folder.appendingPathComponent("a.wav"))
    }

    override func tearDown() async throws { try? FileManager.default.removeItem(at: root) }

    private func message(_ heard: RecordingReading.Heard?) -> String? {
        if case .failure(let problem) = heard { problem.message } else { nil }
    }

    func testTheScanServerIsWokenOnlyWhereARecordingMayBeSent() async {
        let health = ScanSupport.server.absoluteString + "health"
        StubAPI.reset([health: ScanSupport.health])
        Transcriber.wake(ScanSupport.server, maySend: false, session: StubAPI.session())
        Transcriber.wake(nil, maySend: true, session: StubAPI.session())
        Transcriber.wake(ScanSupport.server, maySend: true, session: StubAPI.session())
        for _ in 0..<100 where StubAPI.requests.isEmpty { try? await Task.sleep(nanoseconds: 20_000_000) }
        try? await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertEqual(StubAPI.requests.map(\.url?.absoluteString), [health], "asked once, and for nothing but its health")
        XCTAssertEqual(StubAPI.requests.first?.httpMethod, "GET")
        XCTAssertNil(StubAPI.requests.first?.value(forHTTPHeaderField: "Authorization"), "nothing of the musician's goes with it")
    }

    func testOnlyTheStretchIsAskedForAndItsProgressIsThatRecordings() async {
        var stretches: [Range<Int>?] = [], during: [String] = []
        weak var reading: RecordingReading?
        let one = RecordingReading(sounds: root) { _, stretch, _, _, progress in
            stretches.append(stretch)
            progress(.hearing(done: 1, count: 3, again: false))
            during.append("\(String(describing: reading?.progress(project: "elise", original: "a")?.done)) \(reading?.progress(project: "elise", original: "b") == nil)")
            return .success(HeardMidi.recording([(60, 0, 500)], milliseconds: 1_000))
        }
        reading = one
        var kept = false
        await one.read(.init(project: "elise", original: "a", stretch: 1_000..<2_000), account: account, text: text) { heard in
            if case .success = heard { kept = one.keeping && one.asked != nil }
        }
        XCTAssertEqual(stretches, [1_000..<2_000])
        XCTAssertEqual(during, ["Optional(1) true"])
        XCTAssertTrue(kept, "it is read until its notes are kept")
        XCTAssertNil(one.asked)
        XCTAssertFalse(one.keeping)
    }

    func testStoppedNothingComesOfIt() async {
        let reading = RecordingReading(sounds: root) { _, _, _, _, _ in
            try? await Task.sleep(for: .seconds(30))
            return .failure(RecordingProblem("late"))
        }
        var came = false
        let task = Task { await reading.read(.init(project: "elise", original: "a"), account: account, text: text) { _ in came = true } }
        await until { reading.asked != nil }
        var other: String?
        await reading.read(.init(project: "elise", original: "a"), account: account, text: text) { other = self.message($0) }
        XCTAssertEqual(other, text["polkaRecording.read.other"], "one at a time")
        XCTAssertNotNil(reading.asked, "the first goes on")
        reading.stop()
        XCTAssertNil(reading.asked)
        await task.value
        XCTAssertFalse(came)
    }

    func testASoundThatIsNotHereSendsNothing() async {
        var asked = 0, why: String?
        let reading = RecordingReading(sounds: root) { _, _, _, _, _ in
            asked += 1
            return .failure(RecordingProblem(""))
        }
        await reading.read(.init(project: "elise", original: "away"), account: account, text: text) { why = self.message($0) }
        XCTAssertEqual(asked, 0)
        XCTAssertEqual(why, text["polkaRecording.missing.short"])
    }

    func testEachStretchHasItsOwnResultAndGoesWithThePiece() throws {
        let store = RecordingReads(root: root.appendingPathComponent("Reads"))
        func read(_ stretch: Range<Int>, _ engine: String) -> RecordingRead {
            RecordingRead(stretch, heard: ["engine": engine], entered: ["signature": "3/4"], key: nil)
        }
        try store.keep(read(5_000..<6_000, "b"), of: "a", in: "elise")
        try store.keep(read(1_000..<2_000, "a"), of: "a", in: "elise")
        var again = read(1_000..<2_000, "c")
        again.chords[1_000] = "Em"
        try store.keep(again, of: "a", in: "elise")
        let reads = store.reads(of: "a", in: "elise")
        XCTAssertEqual(reads.map(\.stretch), [1_000..<2_000, 5_000..<6_000])
        XCTAssertEqual(reads.map { $0.fields["engine"] as? String }, ["c", "b"], "read again it takes its place")
        XCTAssertEqual(reads[0].chords, [1_000: "Em"])
        XCTAssertEqual(reads[0].fields["sentFromMs"] as? Int, 1_000)
        XCTAssertEqual((reads[0].fields["entered"] as? [String: String])?["signature"], "3/4")
        XCTAssertEqual(store.reads(of: "b", in: "elise"), [])
        store.removeAll(of: "elise")
        XCTAssertEqual(store.reads(of: "a", in: "elise"), [])
    }
}
