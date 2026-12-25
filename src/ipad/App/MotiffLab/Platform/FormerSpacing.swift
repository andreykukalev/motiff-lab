import Foundation

/// How even the bars were on this iPad before 1.28, when it was a setting of the device (`score.evenBars`): kept apart once,
/// as music-core's settings no longer have it, for the pieces of then, which open as they were and keep it as their own.
enum FormerSpacing {
    static let key = "motiff.formerSpacing"
    static let setting = "score.evenBars"

    /// Keeps what the setting said; once, as the app starts and before its settings are read.
    static func keep(in defaults: UserDefaults = .standard) {
        guard defaults.string(forKey: key) == nil,
              let kept = (defaults.dictionary(forKey: DeviceSettings.storeKey) as? [String: String])?[setting] else { return }
        defaults.set((kept == "off" ? LinesAnswer.Spacing.dense : .even).rawValue, forKey: key)
    }

    static func saved(in defaults: UserDefaults = .standard) -> LinesAnswer.Spacing {
        defaults.string(forKey: key).flatMap(LinesAnswer.Spacing.init) ?? .even
    }
}
