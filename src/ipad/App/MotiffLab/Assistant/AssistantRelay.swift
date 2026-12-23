import Foundation

/// What the API says of the assistant for the signed-in player (`GET /assistant/status`): whether a model is on, the
/// account may use it, it is Pro, and how many turns are left today.
struct AssistantStatus: Equatable, Sendable {
    var configured: Bool
    var allowed: Bool
    var pro: Bool
    var left: Int

    init(configured: Bool, allowed: Bool, pro: Bool, left: Int) {
        self.configured = configured
        self.allowed = allowed
        self.pro = pro
        self.left = left
    }

    init?(_ json: JSONValue?) {
        guard let json, case .object = json else { return nil }
        self.init(configured: json["configured"]?.isTrue ?? false, allowed: json["allowed"]?.isTrue ?? false,
                  pro: json["pro"]?.isTrue ?? false, left: json["left"]?.int ?? 0)
    }

    /// Why nothing may be sent, as a UI text key; nil when a question may go (the web app's StatusNote).
    var note: String? {
        if !configured { return "mentor.notConfigured" }
        if !allowed { return "mentor.notAllowed" }
        if !pro { return "mentor.pro" }
        if left <= 0 { return "mentor.dailyCap" }
        return nil
    }
}

/// Why the API did not answer, as the assistant says it. `offline`: the iPad has no network; `closed`: the panel or the
/// piece closed before the answer was whole, so it was stopped.
enum RelayProblem: String, Equatable, Sendable {
    case notSignedIn, offline, unreachable, notAllowed, pro, consent, tooLarge, dailyCap, refused, server, closed

    /// The UI text key that says it; every one ends with what was (not) sent.
    var note: String {
        switch self {
        case .notSignedIn: "mentor.signIn"
        case .notAllowed: "mentor.notAllowed"
        case .pro: "mentor.pro"
        case .consent: "mentor.noConsent"
        case .tooLarge: "mentor.tooLarge"
        case .dailyCap: "mentor.dailyCap"
        case .refused: "mentor.refused"
        case .offline: "mentor.offline"
        case .unreachable: "mentor.unreachable"
        case .closed: "mentor.closed"
        case .server: "padAssistant.serverError"
        }
    }

    /// The problem an API answer names in its "code", or what its status says: the server's own error (5xx, a cold
    /// start's 502 or 503 too) is tried again, a request it refused (4xx) is asked another way.
    static func of(status: Int, body: Data) -> RelayProblem {
        switch JSONValue.parse(body)?["code"]?.string {
        case "notAllowed": .notAllowed
        case "pro": .pro
        case "consent": .consent
        case "tooLarge": .tooLarge
        case "dailyCap": .dailyCap
        default: status == 401 ? .notSignedIn : status == 413 ? .tooLarge : status >= 500 ? .server : .refused
        }
    }
}

/// The assistant's relay on the Motiff Lab API (0028 section 4), as the web app's AssistantRelay: `GET /assistant/status`
/// before anything is sent, then one `POST /assistant/turn` at a time with the turn the device built, its answer read as
/// it is written (docs/assistant-answer.md, "As it is written"). Nothing goes without
/// a signed-in player's token (`Account.apiRequest`), which carries a tester's plan choice like every other API request.
struct AssistantRelay {
    let session: URLSession
    /// A request to the API at a path with the player's token; nil when nobody is signed in, and then nothing is sent.
    let request: (String) async -> URLRequest?
    /// Why there was no request: nobody is signed in, or the player is and their token could not be had now.
    var noRequest: () async -> RelayProblem = { .notSignedIn }

    /// How long the API may be silent: the model's thinking before its first words (the API gives a turn two minutes,
    /// `Assistant:TimeoutSeconds`), after a cold start of the API.
    static let answerWithin: TimeInterval = 150

    func status() async -> (AssistantStatus?, RelayProblem?) {
        guard let request = await self.request("assistant/status") else { return (nil, await noRequest()) }
        var status: AssistantStatus?
        let problem = await send(request) { status = AssistantStatus($0) }
        return (status, problem ?? (status == nil ? .server : nil))
    }

    /// The server's last reply to the turn's body, or the problem with it; `ready` is told what is ready of the answer each
    /// time there is more of it. The task cancelled, the connection closes, which stops the model.
    func turn(_ body: Data, ready: (AssistantWritten) async -> Void) async -> (AssistantReply?, RelayProblem?) {
        guard var request = await self.request("assistant/turn") else { return (nil, await noRequest()) }
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        request.httpBody = body
        var last: AssistantReply?
        let problem = await send(request) { json in
            switch AssistantReply(json) {
            case let .answering(written)?: await ready(written)
            case let reply?: last = reply
            case nil: break
            }
        }
        if let last { return (last, nil) }
        return (nil, problem ?? .server)
    }

    /// Sends `request` and gives `take` each line of what comes back as JSON, as it comes: an event's data, or a whole
    /// answer, which the API writes in one line. Nil once it ended, or the problem.
    private func send(_ request: URLRequest, take: (JSONValue) async -> Void) async -> RelayProblem? {
        var request = request
        request.timeoutInterval = Self.answerWithin
        do {
            let (bytes, response) = try await session.bytes(for: request)
            defer { bytes.task.cancel() }
            guard let status = (response as? HTTPURLResponse)?.statusCode else { return .unreachable }
            guard (200..<300).contains(status) else {
                var body = Data()
                for try await byte in bytes { body.append(byte) }
                return RelayProblem.of(status: status, body: body)
            }
            for try await line in bytes.lines {
                if let json = JSONValue.parse(line.hasPrefix(Self.eventData) ? String(line.dropFirst(Self.eventData.count)) : line) { await take(json) }
            }
            return nil
        } catch {
            return Connection.isOffline(error) ? .offline : .unreachable
        }
    }

    private static let eventData = "data:"
}
