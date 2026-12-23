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
        didSet { asked = [] }
    }
    static var asked: [String] = []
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
        Self.asked.append(path)
        if path == "turn", Self.turns.isEmpty, let begun = Self.begun, let url = request.url {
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
}
