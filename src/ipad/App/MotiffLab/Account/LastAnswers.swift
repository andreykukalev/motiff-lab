import Foundation

/// What the API last answered an account in one environment, kept on this iPad so that the plan and the number of pieces
/// saved online show at once after a start, while the API, which sleeps when nobody uses it, wakes up (#1389). Only for
/// showing: the servers decide by their own what an account may do. It goes with the account signed out here.
struct LastAnswers {
    let defaults: UserDefaults
    /// The account by MSAL's identifier (`Account.accountId`); nil keeps and knows nothing.
    let account: String?
    let environment: ServerEnvironment

    private enum Answer: String, CaseIterable {
        case plan, pieces, listed
    }

    private static func key(_ answer: Answer, _ account: String, _ environment: ServerEnvironment) -> String {
        "ml-last-\(answer.rawValue).\(environment.rawValue).\(account)"
    }

    private func value(_ answer: Answer) -> Any? {
        account.flatMap { defaults.object(forKey: Self.key(answer, $0, environment)) }
    }

    private func keep(_ value: Any, as answer: Answer) {
        if let account { defaults.set(value, forKey: Self.key(answer, account, environment)) }
    }

    /// The plan last answered.
    var plan: AccountPlan? { (value(.plan) as? Data).flatMap(AccountPlan.read) }

    /// Keeps the API's answer about the plan as it came.
    func keep(plan answer: Data) { keep(answer, as: .plan) }

    /// How many projects were saved online when they were last listed, and when that was.
    var pieces: (count: Int, listed: Date)? {
        guard let count = value(.pieces) as? Int, let listed = value(.listed) as? Date else { return nil }
        return (count, listed)
    }

    func keep(pieces count: Int, listed: Date) {
        keep(count, as: .pieces)
        keep(listed, as: .listed)
    }

    /// Everything kept of an account goes, in every environment.
    static func forget(_ account: String, in defaults: UserDefaults) {
        for environment in ServerEnvironment.allCases {
            for answer in Answer.allCases { defaults.removeObject(forKey: key(answer, account, environment)) }
        }
    }
}
