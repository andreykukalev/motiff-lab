import Foundation

/// What a question looks at (music-core's AskScope, 0028 section 5; the bug "the assistant does not see the selected
/// bars"): the selection, unless the player chose the whole piece while that very selection stood. Bars selected after
/// that are what the next question is about, whatever was chosen before, so the bars just selected always reach the
/// model; with nothing selected it is the whole piece. Ask about the piece chooses the whole piece for the selection that
/// stands then.
struct AssistantScope: Equatable, Sendable {
    /// The passage (onset and end in ticks) that stood when the player chose the whole piece; nil while the selection is
    /// the scope.
    private(set) var wholeFor: [Double]?

    /// The selection, whichever it is.
    static let selection = AssistantScope(wholeFor: nil)

    /// The player's choice: the whole piece (true) or the selection, while `selection` stands.
    static func choose(wholePiece: Bool, selection: ScoreSelection?) -> AssistantScope {
        guard wholePiece, let selection else { return .selection }
        return AssistantScope(wholeFor: [selection.onset, selection.end])
    }

    /// Whether a question now is about the whole piece, with `selection` selected (nil: nothing is).
    func isWholePiece(_ selection: ScoreSelection?) -> Bool {
        guard let selection else { return true }
        return wholeFor == [selection.onset, selection.end]
    }
}

/// Where a question is on its way, as the panel and the chat at the selection say it, under what is ready of its answer:
/// sending (the API's status and the passage's context), the model answering, and looking in the score while music-core
/// runs the model's tool calls on the iPad.
enum AssistantPhase: Equatable, Sendable {
    case idle, sending, answering, lookingUp

    /// The UI text key that says it; nil while nothing is on its way.
    var key: String? {
        switch self {
        case .idle: nil
        case .sending: "padAssistant.sending"
        case .answering: "padAssistant.answering"
        case .lookingUp: "padAssistant.lookingUp"
        }
    }
}

/// What the musician can do about a question with no answer (brief 4.14.6), by the note that says why: pass a gate (sign
/// in, Pro, the consent), put a key of their own right in «Настройки», look again whether the network is back, send it
/// again after a server's error or a model that gave none, or only read why (the account not on the list, the day's
/// questions used, a passage too long, a question the model declined, an app too old).
enum AssistantRecovery: Equatable, Sendable {
    case signIn, pro, consent, key, checkAgain, retry, nothing

    static func of(_ note: String) -> AssistantRecovery {
        switch note {
        case "mentor.signIn": .signIn
        case "mentor.pro": .pro
        case "mentor.noConsent": .consent
        case "mentor.noKey", "mentor.reason.keyRefused", "mentor.reason.modelNotAllowed": .key
        case "mentor.offline", "mentor.unreachable", "mentor.notConfigured": .checkAgain
        case "padAssistant.serverError": .retry
        case "mentor.reason.declined": .nothing
        case let note where note.hasPrefix("mentor.reason."): .retry
        default: .nothing
        }
    }

    /// Whether the note is one of the gates before an answer: signing in, Pro, the consent.
    static func isGate(_ note: String?) -> Bool {
        note.map { [.signIn, .pro, .consent].contains(of($0)) } ?? false
    }

    /// Whether the note is of a question sent, which the API's status knows nothing of: a server's error, the model's reason, the
    /// place or the words refused, a key refused, an app too old.
    static func isOfQuestion(_ note: String) -> Bool {
        of(note) == .retry || isAboutPlace(note)
            || ["mentor.reason.declined", "mentor.reason.keyRefused", "mentor.reason.modelNotAllowed", "mentor.outdated", RelayProblem.refused.note].contains(note)
    }

    /// Whether the note is about the place asked about, so another place may be asked about.
    static func isAboutPlace(_ note: String?) -> Bool {
        note.map { ["mentor.tooManyBars", "mentor.tooLarge", "mentor.noNotes"].contains($0) } ?? false
    }
}

/// What the assistant may do for the signed-in player now, from the API's `/assistant/status` asked when it opens: nil
/// when a question may go, else why not, as a UI text key (the same that a question would get).
enum AssistantStanding {
    static func note(status: AssistantStatus?, problem: RelayProblem?) -> String? {
        guard let status else { return (problem ?? .unreachable).note }
        return status.note
    }

    /// What stands under the words of `note`, as a UI text key: that the question waits here, not sent or sent for
    /// nothing; nil where the words of the note say it themselves (the model's reasons, signing in) and where none is written
    /// (`question` false).
    static func line(_ note: String, question: Bool) -> String? {
        guard question, note != RelayProblem.notSignedIn.note, !note.hasPrefix("mentor.reason.") else { return nil }
        return [RelayProblem.unreachable, .server, .refused].map(\.note).contains(note) ? "padAssistant.kept" : "padAssistant.consent.waits"
    }
}

/// Why an answer broke off, said in one line under the parts that stand (E-assistant-9), as a UI text key by its `note`:
/// the words of the note itself are for a question with no answer at all.
enum AssistantBrokenOff {
    /// The note of an answer the musician stopped.
    static let stopped = "padAssistant.brokenOff.stopped"

    static func line(_ note: String) -> String {
        switch note {
        case "mentor.reason.cutOff": "padAssistant.brokenOff.long"
        case "mentor.reason.timeout": "padAssistant.brokenOff.time"
        case "mentor.reason.toolLimit": "padAssistant.brokenOff.tools"
        case "mentor.reason.modelError": "padAssistant.brokenOff.model"
        case RelayProblem.offline.note, RelayProblem.unreachable.note, RelayProblem.server.note: "padAssistant.brokenOff.connection"
        case RelayProblem.closed.note: "padAssistant.brokenOff.closed"
        case stopped: stopped
        default: "padAssistant.brokenOff.other"
        }
    }
}
