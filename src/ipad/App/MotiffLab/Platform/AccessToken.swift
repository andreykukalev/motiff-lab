import Foundation
@preconcurrency import MSAL

/// What asking for an access token without the player came to (v1.8 с-1). External ID ends a sign-in made with an email
/// one-time passcode after 24 hours, as it does every refresh token of that flow
/// (https://learn.microsoft.com/entra/identity-platform/refresh-tokens#token-lifetime): MSAL then answers
/// `MSALErrorInteractionRequired`, and only signing in again gives a token
/// (https://learn.microsoft.com/entra/msal/objc/error-handling-ios). A system error, such as no connection, comes back as the
/// system's own `NSURLErrorDomain` error; MSAL's internal errors are not handled as anything in particular, and server
/// errors are tried again (same page).
enum AccessToken: Equatable, Sendable {
    case token(String)
    /// Nobody is signed in on this iPad, or the scope is not configured.
    case signedOut
    /// The sign-in expired or was ended by External ID: «Войдите снова».
    case signInAgain
    /// The sign-in service could not be reached: no connection now.
    case offline
    /// No token for another reason (the sign-in service busy, failing or slow, an MSAL internal error): asked again later;
    /// the sign-in stands.
    case unavailable

    /// The token, or nil.
    var value: String? {
        if case .token(let token) = self { return token }
        return nil
    }

    /// MSAL's errors that only signing in again recovers from: interaction required, scopes declined.
    static let signInAgainCodes = [MSALError.interactionRequired.rawValue, MSALError.serverDeclinedScopes.rawValue]
    static let msalDomain = MSALErrorDomain

    /// What a silent request that gave no token came to, from MSAL's error: interaction required, scopes declined or no
    /// error at all need the player to sign in again; no connection is `.offline` (`Connection`); anything else is
    /// `.unavailable`, tried again later.
    static func failure(_ error: Error?) -> AccessToken {
        guard let error = error as NSError? else { return .signInAgain }
        if error.domain == msalDomain, signInAgainCodes.contains(error.code) { return .signInAgain }
        return Connection.isOffline(error) ? .offline : .unavailable
    }

    /// Whether the sign-in counts as expired after this answer, given whether it did before: a token says it holds, «sign
    /// in again» that it ended; no connection, a service that did not answer or nobody signed in says nothing new.
    func signInExpired(was: Bool) -> Bool {
        switch self {
        case .token: false
        case .signInAgain: true
        case .signedOut, .offline, .unavailable: was
        }
    }
}
