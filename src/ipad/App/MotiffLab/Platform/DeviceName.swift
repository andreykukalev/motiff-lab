import Foundation

/// The iPad's model as its owner knows it, «iPad Pro 11″ (M4)»: iPadOS tells only the identifier («iPad16,3»). The chip tells
/// the generations of one size apart in any language.
enum DeviceName {
    /// This iPad, its size written as the language writes numbers.
    static func this(_ locale: Locale) -> String { name(of: identifier, decimal: locale.decimalSeparator ?? ".") }

    /// The iPads iPadOS 17 runs on (everymac.com, "All iPad model identifiers"), by the numbers after «iPad»: several for one iPad, with a
    /// SIM card and without, or with more memory.
    private static let names: [(Int, ClosedRange<Int>, String)] = [
        (7, 1...2, "Pro 12.9″ (A10X)"), (7, 3...4, "Pro 10.5″ (A10X)"), (7, 5...6, "9.7″ (A10)"), (7, 11...12, "10.2″ (A10)"),
        (8, 1...4, "Pro 11″ (A12X)"), (8, 5...8, "Pro 12.9″ (A12X)"), (8, 9...10, "Pro 11″ (A12Z)"), (8, 11...12, "Pro 12.9″ (A12Z)"),
        (11, 1...2, "mini (A12)"), (11, 3...4, "Air (A12)"), (11, 6...7, "10.2″ (A12)"), (12, 1...2, "10.2″ (A13)"),
        (13, 1...2, "Air (A14)"), (13, 4...7, "Pro 11″ (M1)"), (13, 8...11, "Pro 12.9″ (M1)"), (13, 16...17, "Air (M1)"),
        (13, 18...19, "10.9″ (A14)"), (14, 1...2, "mini (A15)"), (14, 3...4, "Pro 11″ (M2)"), (14, 5...6, "Pro 12.9″ (M2)"),
        (14, 8...9, "Air 11″ (M2)"), (14, 10...11, "Air 13″ (M2)"), (15, 3...4, "Air 11″ (M3)"), (15, 5...6, "Air 13″ (M3)"),
        (15, 7...8, "11″ (A16)"), (16, 1...2, "mini (A17 Pro)"), (16, 3...4, "Pro 11″ (M4)"), (16, 5...6, "Pro 13″ (M4)"),
        (16, 8...9, "Air 11″ (M4)"), (16, 10...11, "Air 13″ (M4)"), (17, 1...2, "Pro 11″ (M5)"), (17, 3...4, "Pro 13″ (M5)"),
        (19, 1...2, "mini (A20 Pro)"),
    ]

    /// The name, or the identifier itself for an iPad newer than this list.
    static func name(of identifier: String, decimal: String = ".") -> String {
        let numbers = identifier.dropFirst("iPad".count).split(separator: ",").compactMap { Int($0) }
        guard identifier.hasPrefix("iPad"), numbers.count == 2,
              let found = names.first(where: { $0.0 == numbers[0] && $0.1.contains(numbers[1]) }) else { return identifier }
        return "iPad " + found.2.replacingOccurrences(of: ".", with: decimal)
    }

    /// The simulator tells the iPad it pretends to be in its environment.
    private static var identifier: String {
        if let pretended = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] { return pretended }
        var system = utsname()
        uname(&system)
        return withUnsafeBytes(of: &system.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
    }
}
