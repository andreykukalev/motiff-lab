import Foundation

/// The interface's words, from the shared string files (src/shared/wwwroot/i18n/*.json, copied into the app as i18n/: what
/// the pages and more than one feature folder say, so both apps say the same thing, 0018 section 14) and each feature
/// folder's own (src/ipad/App/MotiffLab/<Folder>/Words/<Folder>.en.json, .ru.json, at the app's top), in the language the
/// player picked in Settings, else the iPad's. Musical text never comes from here: music-core writes it in the language
/// the app asks for, this one.
struct UIText: Sendable {
    let language: String
    private let words: [String: String]
    private let fallback: [String: String]

    /// The languages the interface speaks, music-core's choices for `appearance.language`, Russian first.
    static let languages = ["ru", "en"]
    /// Where the player's own choice is kept on this iPad; nothing is kept until they pick one (Andrei, 2026-11-15).
    static let languageKey = "motiff.language"

    /// The words in the interface's language now. Each screen takes them as it is made, so a new choice builds the screens
    /// again (InterfaceLanguage).
    static var current: UIText { of(language()) }

    /// The interface's language: the one picked in Settings and kept in `store`, else Russian when the iPad prefers it,
    /// else English.
    static func language(in store: UserDefaults = .standard, preferred: [String] = Locale.preferredLanguages) -> String {
        if let chosen = store.string(forKey: languageKey), languages.contains(chosen) { return chosen }
        return preferred.first?.hasPrefix("ru") == true ? "ru" : "en"
    }

    /// The words of one language, read from the app once.
    static func of(_ language: String) -> UIText { language == "ru" ? russian : english }

    private static let english = UIText(language: "en")
    private static let russian = UIText(language: "ru")

    init(language: String, bundle: Bundle = .main) {
        self.language = language
        words = Self.load(language, bundle)
        fallback = language == "en" ? [:] : Self.load("en", bundle)
    }

    /// The text for a key; the key itself when neither language has it, so a missing string shows.
    subscript(key: String) -> String {
        words[key] ?? fallback[key] ?? key
    }

    /// The text for a key with its {0}, {1}, … filled in, as the web app's Text.Format does.
    func format(_ key: String, _ values: String...) -> String {
        format(key, values)
    }

    /// `format` with its values in a list (a notice kept with its values, v1.14).
    func format(_ key: String, _ values: [String]) -> String {
        var result = self[key]
        for (index, value) in values.enumerated() {
            result = result.replacingOccurrences(of: "{\(index)}", with: value)
        }
        return result
    }

    /// The text for a count, in the plural form the language takes: "library.pieces.one" or ".many" in English, and
    /// ".one", ".few" or ".many" in Russian, as the web app's Text.Count does.
    func count(_ key: String, _ number: Int) -> String {
        format("\(key).\(Self.pluralForm(language, number))", String(number))
    }

    static func pluralForm(_ language: String, _ count: Int) -> String {
        guard language == "ru" else { return count == 1 ? "one" : "many" }
        let tens = count % 100
        let units = count % 10
        if units == 1 && tens != 11 { return "one" }
        if (2...4).contains(units) && !(12...14).contains(tens) { return "few" }
        return "many"
    }

    /// The words of one language: the shared file, then the folders' files by name, merged; a key is in one file only
    /// (tests/shared/i18n.test.mjs), and one in two asserts in Debug builds, the first file's text standing.
    private static func load(_ language: String, _ bundle: Bundle) -> [String: String] {
        let folders = (bundle.urls(forResourcesWithExtension: "json", subdirectory: nil) ?? [])
            .filter { $0.lastPathComponent.hasSuffix(".\(language).json") }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        let shared = bundle.url(forResource: language, withExtension: "json", subdirectory: "i18n")
        let files = (shared.map { [$0] } ?? []) + folders
        var words: [String: String] = [:]
        var fileOf: [String: String] = [:]
        for url in files {
            for (key, text) in read(url) {
                if let first = fileOf[key] {
                    assertionFailure("the text \(key) is in \(first) and in \(url.lastPathComponent)")
                    continue
                }
                words[key] = text
                fileOf[key] = url.lastPathComponent
            }
        }
        return words
    }

    private static func read(_ url: URL) -> [String: String] {
        guard let data = try? Data(contentsOf: url),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: String]
        else { return [:] }
        return object
    }
}

/// A place: the bar's printed number (0 for a pickup, as music-core numbers it) and the beat as a selection counts it.
struct BarBeat: Equatable, Sendable {
    var bar: Int
    var beat: Int

    /// bar.beat, "16.2": the short form the roll's heading and a phrase boundary's «Вернуть найденную» still show.
    var text: String { "\(bar).\(beat)" }

    /// The place in words, the one way the app says a place (v1.11 plan item 3, the lead's decision 7): «такт 7, доля 2»,
    /// in a pickup «затакт, доля 2», never "0.2".
    func words(_ text: UIText) -> String {
        bar == 0 ? text.format("bars.pickupBeat", String(beat)) : text.format("notes.at", String(bar), String(beat))
    }

    /// The bar alone, «такт 7» or «затакт» (`barsText`): the place where the shelf has no room for its beat (E-shelf-6).
    func barWords(_ text: UIText) -> String {
        barsText(bar, bar, text)
    }
}

/// "bars 9–12", or "bar 9" (moved from Marks in v1.6 i-18, as Insights names an idea's bars too); a pickup, bar 0 as
/// music-core numbers it, is «затакт», and bars from it «затакт – такт 3» (v1.11 plan item 3). `words` are the keys, where
/// the bars are said in another case (`BarsWords`).
func barsText(_ first: Int, _ last: Int, _ text: UIText, in words: BarsWords = BarsWords()) -> String {
    if first == 0 {
        return last == 0 ? text[words.pickup] : text.format(words.fromPickup, String(last))
    }
    return first == last ? text.format(words.one, String(first)) : text.format(words.range, String(first), String(last))
}

/// The keys `barsText` says bars with: «такты 9–16» by default, and «Из тактов 9–16» on a new draft's card (v1.14,
/// `BarsWords.fromBars`, DraftSheet.swift).
struct BarsWords: Sendable {
    var one = "bars.one"
    var range = "bars.range"
    var pickup = "bars.pickup"
    var fromPickup = "bars.fromPickup"
}

extension UIText {
    /// What recognising says with no scan server to send to (scanning off, or a build without Motiff Lab's server and no
    /// address): that a scan server reads the notes, and where its address is set, Settings · «О приложении» · «Для
    /// проверки» (v1.13 plan item 4); never that a server found no notes, which none was asked (v1.5 r-2b). Sources, Check
    /// and the library's batch say it; the PDF's panel says its first half, with a button that goes there.
    var noScanServer: String { self["import.scanSetUp"] + " " + self["scan.whereAddress"] }
}
