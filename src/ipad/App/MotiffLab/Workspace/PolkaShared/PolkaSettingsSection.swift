import Foundation

/// The parts of «Настройки», in the order of their list (canvas B-97). Only those that are done are here (kit rules,
/// «Ответы разработчику об ассистенте, 23.12»): the rest come at stage 10, each as a case with its name, its icon and
/// its page in `PolkaSettings`.
enum PolkaSettingsSection: CaseIterable {
    /// «Учётная запись и тариф», «Оформление», «Рука», «Названия нот», «Чтение нот», «ИИ», «О приложении».
    case account, appearance, hand, notes, reading, ai, about

    var icon: PolkaIconName {
        switch self {
        case .account: .user
        case .appearance: .sun
        case .hand: .hand
        case .notes: .abc
        case .reading: .read
        case .ai: .spark
        case .about: .info
        }
    }

    func title(_ text: UIText) -> String {
        switch self {
        case .account: text["polkaSettings.account"]
        case .appearance: text["polkaSettings.appearance"]
        case .hand: text["polkaSettings.hand"]
        case .notes: text["polkaSettings.notes"]
        case .reading: text["polkaSettings.reading"]
        case .ai: text["polkaSettings.ai"]
        case .about: text["polkaSettings.about"]
        }
    }
}
