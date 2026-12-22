import Foundation
@preconcurrency import MSAL

/// Who signed in, by what the sign-in says of them: the name and the email to show, from the ID token's claims and what
/// MSAL keeps of the account. Pure; the name the player chose is the profile's (`Account.shownName`).
enum SignInName {
    /// The name to show for the player: from the sign-in's ID token, then the claims MSAL kept.
    static func name(of account: MSALAccount, idToken: String?) -> String {
        shown(claims(of: account).merging(tokenClaims(idToken)) { _, fromToken in fromToken }, username: account.username)
    }

    /// The email the account signs in with, by the claims MSAL kept; nil when it names none.
    static func email(of account: MSALAccount) -> String? {
        email(claims(of: account), username: account.username)
    }

    /// name, then email (External ID may send `emails`), then preferred_username, the first that
    /// is there; "unknown" (External ID's name for a player who gave none at sign-up, and MSAL's) is not a name.
    static func shown(_ claims: [String: Any], username: String?) -> String {
        if let name = text("name", claims) ?? text("email", claims) ?? text("emails", claims) ?? text("preferred_username", claims) { return name }
        let given = [text("given_name", claims), text("family_name", claims)].compactMap { $0 }.joined(separator: " ")
        if !given.isEmpty { return given }
        return known(username) ?? ""
    }

    /// email, `emails`, then a username that is an address; the tenant's own name for an account
    /// (`<id>@<tenant>.onmicrosoft.com`) is no email of the player's.
    static func email(_ claims: [String: Any], username: String?) -> String? {
        [text("email", claims), text("emails", claims), text("preferred_username", claims), known(username)]
            .compactMap { $0 }
            .first { $0.contains("@") && !$0.lowercased().hasSuffix(".onmicrosoft.com") }
    }

    /// The claims in a JWT's payload; empty when it cannot be read.
    static func tokenClaims(_ token: String?) -> [String: Any] {
        let parts = token?.split(separator: ".") ?? []
        guard parts.count >= 2 else { return [:] }
        var payload = String(parts[1]).replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        payload += String(repeating: "=", count: (4 - payload.count % 4) % 4)
        guard let data = Data(base64Encoded: payload),
              let claims = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return [:] }
        return claims
    }

    private static func claims(of account: MSALAccount) -> [String: Any] {
        var claims = account.accountClaims ?? [:]
        for profile in account.tenantProfiles ?? [] {
            claims.merge(profile.claims ?? [:]) { kept, _ in kept }
        }
        return claims
    }

    private static func text(_ key: String, _ claims: [String: Any]) -> String? {
        known((claims[key] as? String) ?? (claims[key] as? [String])?.first)
    }

    /// The value, unless it is empty or "unknown".
    private static func known(_ value: String?) -> String? {
        guard let value = value?.trimmingCharacters(in: .whitespaces), !value.isEmpty, value.lowercased() != "unknown" else { return nil }
        return value
    }
}
