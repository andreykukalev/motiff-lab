import XCTest

@testable import MotiffLab

/// An assistant of one piece for the tests: its conversations in a folder of its own, its consent over settings of its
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

    init() {
        let store = AssistantStore(files: ConversationFiles(folder: folder))
        assistant = AssistantController(store: store, defaults: UserDefaults(suiteName: "assistant-\(UUID().uuidString)")!)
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
        didSet { asked = [] }
    }
    static var asked: [String] = []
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
}
