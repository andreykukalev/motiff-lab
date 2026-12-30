import XCTest

@testable import MotiffLab

/// An assistant of one piece for the tests: its conversations and the musician's observations in a folder of its own, its
/// consent over settings of its own, and a pretend API (`AssistantStub`).
@MainActor
struct AssistantFixture {
    static let ready = (200, Data(#"{"configured": true, "allowed": true, "pro": true, "left": 5}"#.utf8))
    /// Nobody signed in: the relay has no token, so nothing is sent.
    static let signedOut = AssistantRelay(session: .shared, request: { _ in nil })

    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("assistant-\(UUID().uuidString)")
    let assistant: AssistantController

    var store: AssistantStore { AssistantStore(files: ConversationFiles(folder: folder)) }
    var desk: AssistantDesk { assistant.desk }
    var conversations: AssistantConversations { assistant.conversations }
    var observations: ObservationsRecord { ObservationsRecord(folder: folder) }

    init() {
        let store = AssistantStore(files: ConversationFiles(folder: folder))
        let record = ObservationsRecord(folder: folder)
        assistant = AssistantController(store: store, defaults: UserDefaults(suiteName: "assistant-\(UUID().uuidString)")!,
                                        observations: { record })
    }

    /// Open on the piece `piece`, its consent asked of music-core and, with `consent`, given.
    static func opened(consent: Bool = true, piece: String = "p1") async -> AssistantFixture {
        let made = AssistantFixture()
        await made.conversations.load(piece: piece)
        await made.assistant.consent.refresh()
        if consent { await made.assistant.consent.agree() }
        return made
    }

    func remove() {
        try? FileManager.default.removeItem(at: folder)
    }

    /// A relay to the pretend API whose answers each test sets (`AssistantStub.answers`, by the path's last part).
    static func relay() -> AssistantRelay {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [AssistantStub.self]
        return AssistantRelay(session: URLSession(configuration: configuration), request: { path in
            URLRequest(url: URL(string: "https://api.example.test/\(path)")!)
        })
    }
}

/// Tests of the assistant over the music-core of the tests and a pretend API (`AssistantStub`), no network: what each one
/// made is closed and removed after it.
@MainActor
class AssistantTestCase: XCTestCase {
    private var made: [AssistantFixture] = []
    private var opened: [Int32] = []

    override func setUp() async throws {
        AssistantStub.answers = [:]
        AssistantStub.turns = []
        AssistantStub.begun = nil
        AssistantStub.stopped = false
    }

    override func tearDown() async throws {
        for piece in opened { MusicCore.close(piece: piece) }
        for fixture in made { fixture.remove() }
        opened = []
        made = []
        AssistantStub.answers = [:]
        AssistantStub.turns = []
        AssistantStub.begun = nil
        AssistantStub.stopped = false
    }

    func make(consent: Bool = true) async -> AssistantFixture {
        let fixture = await AssistantFixture.opened(consent: consent)
        made.append(fixture)
        return fixture
    }

    /// A question about the whole of the kit's piece, open in music-core.
    func aboutThePiece(language: String = "en") async throws -> AssistantAsk {
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: language, title: example.title).get()
        opened.append(piece.id)
        return AssistantAsk(piece: piece.id, selection: nil, wholePiece: true, scope: "The whole piece", language: language, relay: AssistantFixture.relay())
    }

    let answer = (200, Data(AssistantStub.answer.utf8))

    func status(configured: Bool = true, allowed: Bool = true, pro: Bool = true, left: Int = 5) -> (Int, Data) {
        (200, Data(#"{"configured": \#(configured), "allowed": \#(allowed), "pro": \#(pro), "left": \#(left)}"#.utf8))
    }

    /// Sends `question` and waits until the model is being asked; the task ends once the answer, let go by
    /// `letGo`, has been taken.
    func held(_ question: String, _ desk: AssistantDesk, _ ask: AssistantAsk) async throws -> Task<Void, Never> {
        AssistantStub.answers = ["status": status(), "turn": answer]
        AssistantStub.begun = Data()
        desk.question.text = question
        let sending = Task { await desk.send(about: ask) }
        for _ in 0..<500 where !AssistantStub.asked.contains("turn") { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertTrue(AssistantStub.asked.contains("turn"), "the question is on its way")
        return sending
    }

    func letGo() {
        AssistantStub.release.signal()
    }

    /// Sends a question whose answer has begun with one part shown; its task ends once `letGo` or a stop has ended it.
    func begun(_ desk: AssistantDesk) async throws -> Task<Void, Never> {
        AssistantStub.answers = ["status": status()]
        AssistantStub.begun = AssistantEvents.stream(AssistantEvents.reply("answering", parts: 0), AssistantEvents.reply("answering", parts: 1))
        desk.question.text = "Why?"
        let ask = try await aboutThePiece()
        let sending = Task { await desk.send(about: ask) }
        for _ in 0..<500 where desk.askedHere?.reply?.parts.count != 1 { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(desk.askedHere?.reply?.parts.map(\.heading), ["Part 1"], "read before the rest is written")
        XCTAssertEqual(desk.phase, .answering)
        XCTAssertEqual(desk.question.text, "", "it stands in the conversation, and the field is free (B-24l)")
        return sending
    }
}

extension AssistantStore {
    /// Keeps these conversations of the piece beside its others, each in the place of the one it was.
    func keep(_ chats: [AssistantChat], of piece: String) {
        change(piece) { kept in kept = kept.filter { old in !chats.contains { $0.id == old.id } } + chats }
    }
}

/// A turn's reply as the API writes it, one line of JSON; and the events of one read as it is written.
enum AssistantEvents {
    /// An answer of `parts` parts under its point; `kind` "answering" while it is written, `reason` when it broke off.
    static func reply(_ kind: String, parts: Int, reason: String? = nil) -> String {
        let headed = (0..<parts).map { #"{"heading": "Part \#($0 + 1)", "source": "reading", "blocks": [], "actions": []}"# }.joined(separator: ", ")
        let why = reason.map { #", "reason": "\#($0)""# } ?? ""
        return #"{"kind": "\#(kind)"\#(why), "text": "A minor, \#(parts)", "answer": {"lead": [{"text": "A minor"}], "more": [], "sources": [], "missing": [], "parts": [\#(headed)], "facts": [], "terms": []}}"#
    }

    static func stream(_ replies: String...) -> Data {
        Data(replies.map { "data: \($0)\n\n" }.joined().utf8)
    }
}

/// A pretend API for the relay: answers by the request path's last part ("status", "turn"); no answer is a lost connection.
final class AssistantStub: URLProtocol {
    /// Set at the start of each test, which forgets what was asked before.
    static var answers: [String: (Int, Data)] = [:] {
        didSet { (asked, sent, keys) = ([], [], []) }
    }
    static var asked: [String] = []
    /// The musician's own key each request came with, nil without one.
    static var keys: [String?] = []
    /// The bodies of the turns asked for.
    static var sent: [JSONValue] = []
    /// A checked answer as the API sends it, in one line.
    static let answer = #"""
        {"kind": "answer", "text": "A minor [[key]]", "answer": {"lead": [{"text": "A minor"}], "more": [], "sources": ["reading"], \#
        "missing": [], "parts": [], "facts": [], "terms": []}}
        """#
    /// Turns answered one after another before `answers["turn"]`, each 200: a question's tool calls, then its answer.
    static var turns: [Data] = []
    /// What a turn, the first after `turns`, sends at once (empty: nothing yet); then it is kept on its way until `release` lets it go, and
    /// `answers["turn"]` goes on from there: no answer there is a connection lost midway.
    static var begun: Data?
    static let release = DispatchSemaphore(value: 0)
    /// A turn begun was ended, by its last words or by the device closing it.
    static var stopped = false
    private var ended = false

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let path = request.url?.lastPathComponent ?? ""
        // Read before the turn is told: a test that saw it may set `begun` for the next one at once, and this turn, no longer
        // held, would leave its `release` to the next test's.
        let held = path == "turn" && Self.turns.isEmpty ? Self.begun : nil
        if path == "turn" { Self.sent.append(Self.body(of: request)) }
        Self.asked.append(path)
        Self.keys.append(request.value(forHTTPHeaderField: AssistantRelay.keyHeader))
        if let begun = held, let url = request.url {
            respond(200, url)
            client?.urlProtocol(self, didLoad: begun)
            DispatchQueue.global().async { [self] in
                Self.release.wait()
                goOn()
            }
            return
        }
        let queued: (Int, Data)? = path == "turn" && !Self.turns.isEmpty ? (200, Self.turns.removeFirst()) : nil
        guard let (status, body) = queued ?? Self.answers[path], let url = request.url else {
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
            return
        }
        respond(status, url)
        client?.urlProtocol(self, didLoad: body)
        client?.urlProtocolDidFinishLoading(self)
    }

    private func respond(_ status: Int, _ url: URL) {
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: ["Content-Type": "text/event-stream"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
    }

    private func goOn() {
        guard !ended else { return }
        if let rest = Self.answers["turn"]?.1 {
            client?.urlProtocol(self, didLoad: rest)
            client?.urlProtocolDidFinishLoading(self)
        } else {
            client?.urlProtocol(self, didFailWithError: URLError(.networkConnectionLost))
        }
    }

    override func stopLoading() {
        ended = true
        if Self.begun != nil { Self.stopped = true }
    }

    /// What a request carries: the session hands it to a protocol as a stream.
    private static func body(of request: URLRequest) -> JSONValue {
        guard let stream = request.httpBodyStream else { return request.httpBody.flatMap(JSONValue.parse) ?? .null }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 64 * 1024)
        while case let count = stream.read(&buffer, maxLength: buffer.count), count > 0 { data.append(contentsOf: buffer[..<count]) }
        return JSONValue.parse(data) ?? .null
    }
}
