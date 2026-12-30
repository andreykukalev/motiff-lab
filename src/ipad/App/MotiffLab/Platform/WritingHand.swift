import Foundation

/// The hand the musician writes with, as chosen in «Настройки», «Рука» (behavior.md, 4.11.9): told by the lean of the stylus unless
/// they say. «Назад» stands opposite it, and the palette opens on its side while the lean is not known.
enum WritingHand: String, CaseIterable {
    case byLean, right, left

    static let key = "motiff.stylus.hand"
    /// Another was chosen.
    static let changed = Notification.Name("motiff.stylus.hand.changed")

    /// Nil: the stylus tells.
    var isLeft: Bool? {
        switch self {
        case .byLean: nil
        case .right: false
        case .left: true
        }
    }

    static func chosen(in defaults: UserDefaults = .standard) -> WritingHand {
        defaults.string(forKey: key).flatMap(WritingHand.init(rawValue:)) ?? .byLean
    }

    func choose(in defaults: UserDefaults = .standard) {
        defaults.set(rawValue, forKey: Self.key)
        NotificationCenter.default.post(name: Self.changed, object: nil)
    }
}
