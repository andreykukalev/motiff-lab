import Foundation

/// A tempo as a field takes it (the recording's frame, E-frame-2; «Свой темп»): digits alone, three at most, as the
/// fastest tempo has.
enum TypedTempo {
    /// `typed` as the field keeps it: its digits, no more than a tempo has.
    static func digits(_ typed: String) -> String {
        String(typed.filter { $0.isASCII && $0.isNumber }.prefix(length))
    }

    /// The beats a minute typed; nil when empty or 0.
    static func beats(_ typed: String) -> Int? {
        Int(digits(typed)).flatMap { $0 > 0 ? $0 : nil }
    }

    private static let length = 3
}
