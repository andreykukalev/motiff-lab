import XCTest

@testable import MotiffLab

/// An assistant of one piece for the tests: its conversations and the musician's observations in a folder of its own, its consent over settings of its
/// own, and a pretend API (`AssistantStub`).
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
    }

    override func tearDown() async throws {
        for piece in opened { MusicCore.close(piece: piece) }
        for fixture in made { fixture.remove() }
        opened = []
        made = []
        AssistantStub.answers = [:]
        AssistantStub.turns = []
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
}

extension AssistantStore {
    /// Keeps these conversations of the piece beside its others, each in the place of the one it was.
    func keep(_ chats: [AssistantChat], of piece: String) {
        change(piece) { kept in kept = kept.filter { old in !chats.contains { $0.id == old.id } } + chats }
    }
}

/// A pretend API for the relay: answers by the request path's last part ("status", "turn"); no answer is a lost connection.
final class AssistantStub: URLProtocol {
    /// Set at the start of each test, which forgets what was asked before.
    static var answers: [String: (Int, Data)] = [:] {
        didSet { (asked, sent) = ([], []) }
    }
    static var asked: [String] = []
    /// The bodies of the turns asked for.
    static var sent: [JSONValue] = []
    /// A checked answer as the API sends it.
    static let answer = #"""
        {"kind": "answer", "text": "A minor [[key]]", "answer": {"lead": [{"text": "A minor"}], "more": [], "sources": ["reading"],
         "missing": [], "parts": [], "facts": [], "terms": []}}
        """#
    /// Turns answered one after another before `answers["turn"]`, each 200: a question's tool calls, then its answer.
    static var turns: [Data] = []
    /// While true, a turn waits (`inTurn`) until `release` lets it go: a question kept on its way.
    static var holdTurn = false
    static var inTurn = false
    static let release = DispatchSemaphore(value: 0)

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let path = request.url?.lastPathComponent ?? ""
        if path == "turn", Self.holdTurn {
            Self.inTurn = true
            Self.release.wait()
            Self.inTurn = false
        }
        Self.asked.append(path)
        if path == "turn" { Self.sent.append(Self.body(of: request)) }
        let queued: (Int, Data)? = path == "turn" && !Self.turns.isEmpty ? (200, Self.turns.removeFirst()) : nil
        guard let (status, body) = queued ?? Self.answers[path], let url = request.url,
              let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)
        else {
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: body)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}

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
