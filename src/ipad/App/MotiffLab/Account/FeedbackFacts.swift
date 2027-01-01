import Foundation

/// What goes with every message so that an error can be found: the build, the system, the iPad's model and the interface's
/// language, as the form shows them.
struct FeedbackFacts: Codable, Equatable, Sendable {
    /// «Motiff Lab 1.39», or the branch and commit of a build of no version.
    let app: String
    let system: String
    let device: String
    /// The language in its own name, «русский».
    let language: String

    static func now(language: String = AppLanguage.current) -> FeedbackFacts {
        let locale = Locale(identifier: language)
        return FeedbackFacts(
            app: app(version: BuildInfo.bundled.version), system: system(ProcessInfo.processInfo.operatingSystemVersion),
            device: DeviceName.this(locale), language: locale.localizedString(forLanguageCode: language) ?? language)
    }

    /// A version's tag says «v1.39», the musician reads «1.39».
    static func app(version: String, name: String = AppIdentity.name) -> String {
        let isTag = version.hasPrefix("v") && version.dropFirst().first?.isNumber == true
        return "\(name) \(isTag ? String(version.dropFirst()) : version)"
    }

    static func system(_ version: OperatingSystemVersion) -> String {
        "iPadOS \(version.majorVersion).\(version.minorVersion)" + (version.patchVersion > 0 ? ".\(version.patchVersion)" : "")
    }
}
