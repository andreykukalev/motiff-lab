import Foundation

/// What became of a message sent to the server.
enum FeedbackAnswer: Equatable, Sendable {
    /// The support mailbox has it: the server says so only then (0055).
    case sent
    /// This iPad has no connection.
    case offline
    /// The server cannot answer to the address.
    case badAddress
    /// Anything else: no answer in time, a mailbox that took no letter or is not set, too many messages.
    case failed
}

/// Sends a message to the Motiff Lab API without a sign-in and without saying whose it is (0055).
struct FeedbackSender: Sendable {
    let session: URLSession
    /// The address of `feedback` on the server of the environment the app works in; nil in a build that knows no server.
    let address: @MainActor @Sendable () -> URL?

    /// How long the server may be silent: it gives the mail server half a minute, after it may have had to start.
    static let answerWithin: TimeInterval = 90

    private struct Refusal: Decodable { let code: String? }

    func send(_ body: Data) async -> FeedbackAnswer {
        guard let url = await address() else { return .failed }
        var request = URLRequest(url: url, timeoutInterval: Self.answerWithin)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = body
        do {
            let (answer, response) = try await session.data(for: request)
            switch (response as? HTTPURLResponse)?.statusCode {
            case 202: return .sent
            case 400 where (try? JSONDecoder().decode(Refusal.self, from: answer))?.code == "email": return .badAddress
            default: return .failed
            }
        } catch {
            return Connection.isOffline(error) ? .offline : .failed
        }
    }
}
