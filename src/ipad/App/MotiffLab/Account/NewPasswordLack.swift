import Foundation

/// What a new password still lacks of the rule under its field (kit rules, «Правило пароля»; canvas AC-26): said on the iPad
/// before anything is sent. A help only: the sign-in service has a check of its own, which decides
/// (https://learn.microsoft.com/entra/identity/authentication/concept-password-ban-bad-combined-policy).
struct NewPasswordLack: Equatable {
    /// The kinds of characters, in the order the rule names them.
    enum Kind: String, CaseIterable {
        case lower, upper, digit, symbol

        /// Of a character the rule takes; what is neither a letter nor a digit is a symbol, a space too.
        init(_ character: Character) {
            self = character.isLowercase ? .lower : character.isUppercase ? .upper : character.isNumber ? .digit : .symbol
        }
    }

    static let leastCharacters = 8
    static let leastKinds = 3

    /// It holds what is not in Latin: nothing else is counted until that is gone.
    var isNotLatin = false
    /// How many characters more.
    var characters = 0
    /// How many kinds more, of those in `absent`.
    var kinds = 0
    var absent: [Kind] = []

    /// Nil when the rule is kept, and for an empty password: that is missing, not wrong (`SignInProblem.passwordMissing`).
    init?(_ password: String) {
        guard !password.isEmpty else { return nil }
        guard password.allSatisfy(\.isASCII) else {
            isNotLatin = true
            return
        }
        let present = Set(password.map { Kind($0) })
        characters = max(Self.leastCharacters - password.count, 0)
        kinds = max(Self.leastKinds - present.count, 0)
        if kinds > 0 { absent = Kind.allCases.filter { !present.contains($0) } }
        if characters == 0, kinds == 0 { return nil }
    }
}
