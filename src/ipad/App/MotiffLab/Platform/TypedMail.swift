import Foundation

/// Whether what was typed has the shape of a mail address, one rule for the sign-in and for «Написать нам»: a name, one «@»
/// and a domain of two parts or more, with no space in it. Whether it exists only a letter tells.
enum TypedMail {
    static func isMail(_ typed: String) -> Bool {
        let parts = typed.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty, !typed.contains(where: \.isWhitespace) else { return false }
        let domain = parts[1].split(separator: ".", omittingEmptySubsequences: false)
        return domain.count > 1 && !domain.contains(where: \.isEmpty)
    }
}
