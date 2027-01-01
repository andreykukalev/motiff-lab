import Foundation

/// What «Почта для ответа» holds: nothing (it need not), an address, one that looks mistyped and how it may have been meant
/// (MSG-08: offered, never insisted on), or no address (MSG-09: to be corrected or erased before sending).
enum FeedbackAddress: Equatable, Sendable {
    case none, fits, mistyped(meant: String), wrong

    init(typed: String) {
        let mail = Self.trimmed(typed)
        if mail.isEmpty {
            self = .none
        } else if !Self.canBeAnswered(mail) {
            self = .wrong
        } else {
            self = Self.meant(mail).map { .mistyped(meant: $0) } ?? .fits
        }
    }

    static func trimmed(_ typed: String) -> String { typed.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// The services whose names are mistyped most among our musicians.
    private static let services = (
        "gmail.com googlemail.com icloud.com outlook.com hotmail.com yahoo.com proton.me protonmail.com "
            + "yandex.ru mail.ru rambler.ru inbox.ru ukr.net").split(separator: " ").map(String.init)
    /// Services of their own one letter away from those.
    private static let others = Set("mail.com email.com ymail.com inbox.lv inbox.lt".split(separator: " ").map(String.init))

    /// What the server asks of an address beyond its shape (FeedbackMessage.AddressIn): it becomes a header of the letter.
    private static func canBeAnswered(_ mail: String) -> Bool {
        guard TypedMail.isMail(mail), mail.utf16.count <= 254, let at = mail.firstIndex(of: "@") else { return false }
        let name = mail[..<at]
        let refused = CharacterSet(charactersIn: "<>()[],;:\\\"").union(.controlCharacters)
        return mail.unicodeScalars.allSatisfy { !refused.contains($0) }
            && name.allSatisfy(\.isASCII) && !name.hasPrefix(".") && !name.hasSuffix(".") && !name.contains("..")
            && mail[mail.index(after: at)...].split(separator: ".").allSatisfy { !$0.hasPrefix("-") && !$0.hasSuffix("-") }
    }

    /// The address with the service it was one slip away from, or nil.
    private static func meant(_ mail: String) -> String? {
        guard let at = mail.firstIndex(of: "@") else { return nil }
        let domain = mail[mail.index(after: at)...].lowercased()
        guard !others.contains(domain), !services.contains(domain) else { return nil }
        return services.first { isOneSlip(domain, from: $0) }.map { mail[...at] + $0 }
    }

    /// One letter wrong, missing or too many, or two neighbours swapped: what is left between the common start and end.
    static func isOneSlip(_ typed: String, from meant: String) -> Bool {
        var (typed, meant) = (Array(typed)[...], Array(meant)[...])
        while let first = typed.first, first == meant.first { (typed, meant) = (typed.dropFirst(), meant.dropFirst()) }
        while let last = typed.last, last == meant.last { (typed, meant) = (typed.dropLast(), meant.dropLast()) }
        switch (typed.count, meant.count) {
        case (1, 1), (0, 1), (1, 0): return true
        case (2, 2): return typed.first == meant.last && typed.last == meant.first
        default: return false
        }
    }
}
