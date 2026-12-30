import Foundation

/// The parts of «Настройки», in the order of their list (canvas B-97). Only those that are done are here (kit rules,
/// «Ответы разработчику об ассистенте, 23.12»): the rest come at stage 10, each as a case with its name, its icon and
/// its page in `PolkaSettings`.
enum PolkaSettingsSection: CaseIterable {
    /// «Учётная запись и тариф», «Рука», «Названия нот», «ИИ», «О приложении».
    case account, hand, notes, ai, about

    var icon: PolkaIconName {
        switch self {
        case .account: .user
        case .hand: .hand
        case .notes: .abc
        case .ai: .spark
        case .about: .info
        }
    }

    func title(_ text: UIText) -> String {
        switch self {
        case .account: text["polkaSettings.account"]
        case .hand: text["polkaSettings.hand"]
        case .notes: text["polkaSettings.notes"]
        case .ai: text["polkaSettings.ai"]
        case .about: text["polkaSettings.about"]
        }
    }
}
