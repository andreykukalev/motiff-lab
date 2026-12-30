import Foundation

#if DEBUG
/// `-ml-screens-server <json>` (the UI tests' walk, Debug builds only): the Motiff Lab API pretended on the iPad, with a
/// player signed in to it, so the walk sees the account and the assistant with no sign-in and no server. `Account` takes
/// its `session`, whose every request ends here and never reaches a network, and its `player`; without the argument
/// `session` is the app's own and there is no player. Only `Account` is pretended to: scanning and transcribing
/// (`Import/`) have sessions of their own and would reach their server. The JSON: {"player": the name, "pro": false for
/// the free plan, "turns": what the assistant answers, turn by turn, each {"events": [the replies of
/// docs/assistant-answer.md], "then": those that come a while after them}}; a turn past the last finds no
/// network. The pieces saved online are kept for the launch, as the sync reads back what it sent.
final class ScreensServer: URLProtocol {
    static let player = said?["player"] as? String

    static let session: URLSession = {
        guard player != nil else { return .shared }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ScreensServer.self]
        return URLSession(configuration: configuration)
    }()

    private static let said: [String: Any]? = {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-ml-screens-server"), arguments.indices.contains(index + 1) else { return nil }
        return (try? JSONSerialization.jsonObject(with: Data(arguments[index + 1].utf8))) as? [String: Any]
    }()
    private static let pro = said?["pro"] as? Bool ?? true
    /// Requests come on the session's own threads.
    private static let lock = NSLock()
    private static var turns = said?["turns"] as? [[String: Any]] ?? []
    private static var saved: [String: Data] = [:]

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() { rest?.cancel() }
    /// What of a turn comes later.
    private var rest: DispatchWorkItem?
    /// How much later, in seconds: time to close the assistant's panel and open it again.
    private static let later = 6.0

    override func startLoading() {
        guard let url = request.url else { return }
        guard url.lastPathComponent == "turn" else {
            let (status, body) = answer(url)
            send(status, body, url)
            client?.urlProtocolDidFinishLoading(self)
            return
        }
        guard let turn = Self.lock.withLock({ Self.turns.isEmpty ? nil : Self.turns.removeFirst() }) else {
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
            return
        }
        send(200, Self.events(turn["events"]), url)
        guard let then = turn["then"] else {
            client?.urlProtocolDidFinishLoading(self)
            return
        }
        let rest = DispatchWorkItem { [weak self] in
            guard let self else { return }
            client?.urlProtocol(self, didLoad: Self.events(then))
            client?.urlProtocolDidFinishLoading(self)
        }
        self.rest = rest
        DispatchQueue.global().asyncAfter(deadline: .now() + Self.later, execute: rest)
    }

    private static func events(_ said: Any?) -> Data {
        (said as? [Any] ?? []).map { Data("data: ".utf8) + json($0) + Data("\n\n".utf8) }.reduce(Data(), +)
    }

    /// What the API answers at `url`, but for a turn.
    private func answer(_ url: URL) -> (Int, Data) {
        let one = url.lastPathComponent
        switch one {
        case "account":
            let features = ["scan", "transcribe", "saveOnline", "assistant"].map { ($0, Self.pro) }
            return (200, Self.json(["plan": Self.pro ? "pro" : "free", "features": Dictionary(uniqueKeysWithValues: features)] as [String: Any]))
        case "profile":
            return (200, Self.json(["name": Self.player ?? ""]))
        case "status":
            return (200, Self.json(["configured": true, "allowed": true, "pro": Self.pro, "left": 5] as [String: Any]))
        case "projects":
            let ids = Self.lock.withLock { Self.saved.keys.sorted() }
            return (200, Self.json(ids.map { ["id": $0, "fileName": $0, "savedAt": "2026-12-23T10:00:00Z"] }))
        default:
            guard request.httpMethod == "PUT" else { return Self.lock.withLock { Self.saved[one] }.map { (200, $0) } ?? (404, Data()) }
            // The playlists are no piece: they are taken and not listed.
            if one != "playlists" { Self.lock.withLock { Self.saved[one] = Self.body(of: request) } }
            return (201, Data())
        }
    }

    private func send(_ status: Int, _ body: Data, _ url: URL) {
        guard let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: ["ETag": "\"1\""]) else { return }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: body)
    }

    private static func json(_ value: Any) -> Data {
        (try? JSONSerialization.data(withJSONObject: value)) ?? Data()
    }

    /// What a request carries: the session hands it to a protocol as a stream.
    private static func body(of request: URLRequest) -> Data {
        guard let stream = request.httpBodyStream else { return request.httpBody ?? Data() }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 64 * 1024)
        while case let count = stream.read(&buffer, maxLength: buffer.count), count > 0 { data.append(contentsOf: buffer[..<count]) }
        return data
    }
}
#endif
