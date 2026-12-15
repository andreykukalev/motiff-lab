import Foundation

// The old interface's words for what Platform's kept types tell by a reason (v2.0 stage 0, docs/v20-kept-layer.md): it
// goes with `UIText` at the cutover, and no kept type reads it.

extension EngraveError {
    /// What the player is told, in the language the piece was opened in.
    var message: String {
        let text = UIText.of(language)
        switch reason {
        case .said(let words): return words
        case .unreadablePdf: return text["pdf.unreadable"]
        case .noAnswer: return text["opening.noAnswer"]
        case .notOpened: return text["opening.failed"]
        case .noNotation: return text["opening.noNotation"]
        case .notLaidOut: return text["opening.notLaidOut"]
        }
    }
}

extension ProjectError {
    /// What the player is told, in the interface's language.
    var message: String {
        let text = UIText.current
        switch reason {
        case .said(let words): return words
        case .notSaved: return text["opening.notSaved"]
        case .unreadable: return text["opening.unreadable"]
        case .noAnswer: return text["parts.pdf.failedNoWord"]
        }
    }
}

extension OnlineFailure {
    /// Its line's key, the web's own words (Account/OnlineProjects.cs).
    var key: String {
        switch self {
        case .signedOut: "online.signInFirst"
        case .notFound: "online.notFound"
        case .offline: "online.offline"
        case .problem: "online.problem"
        }
    }
}

extension FacadeAnswer {
    /// Why an answer was not read, for the screen's problem line: music-core's words for a refusal, else that it gave no
    /// answer to read.
    static func problem(_ text: String) -> String {
        message(text) ?? UIText.current["parts.pdf.failedNoWord"]
    }
}
