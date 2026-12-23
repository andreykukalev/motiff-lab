import Foundation

/// How the assistant's consent stands, as the page «ИИ» of «Настройки» says it (kit rules, «Согласие отозвано (B-160)»;
/// canvas B-98, B-160): its words and what its one button does. Pure; the rules are `AssistantConsent`'s and music-core's.
enum AssistantConsentStatus: Equatable, Sendable {
    /// Never asked, or «Не сейчас» each time.
    case never
    case given(Date)
    case withdrawn(Date)
    /// Agreed to, but the list or the company is another now, or the consent is of 1.x (E-assistant-2).
    case outdated

    init(agreement: AssistantAgreement?, covers: Bool) {
        if let withdrawn = agreement?.withdrawn {
            self = .withdrawn(withdrawn)
        } else if covers, let agreed = agreement?.agreed {
            self = .given(agreed)
        } else {
            self = agreement == nil ? .never : .outdated
        }
    }

    var isGiven: Bool {
        if case .given = self { return true }
        return false
    }

    /// «Согласие дано 22 декабря».
    func title(_ text: UIText, now: Date = Date(), zone: TimeZone = .current) -> String {
        switch self {
        case .never: text["padAssistant.consent.none"]
        case .given(let day): text.format("padAssistant.consent.given", text.day(day, now: now, zone: zone))
        case .withdrawn(let day): text.format("padAssistant.consent.withdrawn", text.day(day, now: now, zone: zone))
        case .outdated: text["padAssistant.consent.outdated"]
        }
    }

    func line(_ text: UIText) -> String {
        switch self {
        case .never: text["padAssistant.consent.none.line"]
        case .given: text["padAssistant.consent.given.line"]
        case .withdrawn: text["padAssistant.consent.withdrawn.line"]
        case .outdated: text["padAssistant.consent.outdated.line"]
        }
    }

    /// «Отозвать согласие» or «Дать согласие».
    func action(_ text: UIText) -> String {
        text[isGiven ? "padAssistant.consent.withdraw" : "padAssistant.consent.give"]
    }

    /// Over the list: what the assistant gets, or would get after the consent, seen before «Дать согласие».
    func heading(_ text: UIText) -> String {
        text[isGiven ? "padAssistant.consent.receives" : "padAssistant.consent.wouldReceive"]
    }
}

extension AssistantConsent {
    /// How it stands now; nil until music-core's list was read.
    var status: AssistantConsentStatus? {
        list == nil ? nil : AssistantConsentStatus(agreement: agreement, covers: isGiven)
    }
}
