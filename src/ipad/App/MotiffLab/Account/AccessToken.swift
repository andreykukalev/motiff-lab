import Foundation

/// What asking for an access token without the player came to (v1.8 с-1). External ID ends a sign-in made with an email
/// one-time passcode after 24 hours, as it does every refresh token of that flow
/// (https://learn.microsoft.com/entra/identity-platform/refresh-tokens#token-lifetime): MSAL then answers
/// `MSALErrorInteractionRequired`, and only signing in again gives a token
/// (https://learn.microsoft.com/entra/msal/objc/error-handling-ios). A system error, such as no connection, comes back as the
/// system's own `NSURLErrorDomain` error (same page).
enum AccessToken: Equatable, Sendable {
    case token(String)
    /// Nobody is signed in on this iPad, or the scope is not configured.
    case signedOut
    /// The sign-in expired or was ended by External ID: «Войдите снова».
    case signInAgain
    /// The sign-in service could not be reached: no connection now.
    case offline

    /// The token, or nil.
    var value: String? {
        if case .token(let token) = self { return token }
        return nil
    }

    /// What a silent request that gave no token came to, from MSAL's error: a system's network error is no connection; any
    /// other (interaction required, scopes declined, no token in the cache, an internal error) needs the player to sign in
    /// again, which MSAL's interactive request recovers from.
    static func failure(_ error: Error?) -> AccessToken {
        (error as NSError?)?.domain == NSURLErrorDomain ? .offline : .signInAgain
    }

    /// Whether the sign-in counts as expired after this answer, given whether it did before: a token says it holds, «sign
    /// in again» that it ended; no connection or nobody signed in says nothing new.
    func signInExpired(was: Bool) -> Bool {
        switch self {
        case .token: false
        case .signInAgain: true
        case .signedOut, .offline: was
        }
    }
}
