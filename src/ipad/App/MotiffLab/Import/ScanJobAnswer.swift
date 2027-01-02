import Foundation

/// What a request on a scan job came to.
enum ScanJobAnswer: Equatable {
    /// Nothing was sent: the player must sign in (`ScanServer.sign`).
    case refused(ScanProblem)
    /// Nothing was sent: this iPad has no connection now.
    case offline
    /// Nothing reached the server, why: its host not found or not connected to, or the sign-in service gave no token.
    case unsent(ScanProblem)
    /// Sent, and no answer, or none in time: the server may have taken it.
    case unanswered
    case answered(status: Int, body: Data)

    /// The state is asked again after it, the pause growing: no connection, nothing reached the server, no answer, or the
    /// server busy or failing.
    var isMiss: Bool {
        switch self {
        case .refused: false
        case .offline, .unsent, .unanswered: true
        case .answered(let status, _): ScanJobs.isMiss(status)
        }
    }

    /// The server is asleep or restarting: no answer, or a gateway's 502, 503 or 504 (v1.8 с-2).
    var isWaking: Bool {
        switch self {
        case .refused, .offline, .unsent: false
        case .unanswered: true
        case .answered(let status, _): ScanJobs.isWaking(status)
        }
    }

    /// Nothing of the request reached the server, so sending it again cannot make a job twice: no connection, the host not
    /// reached, no token, the server busy (429) or its gateway with no server started behind it (502, 503). Not a 504, a
    /// 500 or a connection lost: the server may have taken it.
    var reachedNothing: Bool {
        switch self {
        case .offline, .unsent: true
        case .refused, .unanswered: false
        case .answered(let status, _): [429, 502, 503].contains(status)
        }
    }

    /// An answer as the player's words: its body for a 2xx, else why not; a gateway's 502, 503 or 504 after the asks again
    /// is a server that does not answer.
    @MainActor
    func body(from target: ScanTarget) -> Result<Data, ScanProblem> {
        switch self {
        case .refused(let problem), .unsent(let problem): return .failure(problem)
        case .offline: return .failure(.offline)
        case .unanswered: return .failure(.unreachable(target.address))
        case .answered(let status, _) where ScanJobs.isWaking(status): return .failure(.unreachable(target.address))
        case .answered(let status, let body):
            return (200..<300).contains(status) ? .success(body) : .failure(ScanServer.problem(status, body, hosted: target.hosted, engine: nil))
        }
    }
}
