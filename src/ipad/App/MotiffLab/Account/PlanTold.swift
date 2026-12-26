import Foundation

/// What the app says of the signed-in player's plan (`Account`): at first the API's last answer kept on this iPad
/// (`LastAnswers`), then what it answers now; whether it is being asked, and whether the last ask failed.
struct PlanTold: Equatable, Sendable {
    private(set) var plan: AccountPlan?
    /// Whether the plan is an answer to an ask made since it was last `start`ed: until then it is asked again.
    private(set) var answered = false
    private(set) var asking = false
    private(set) var failed = false
    /// Counts the asks, so only the latest one's answer is taken.
    private var asks = 0

    /// Another account, another environment or another choice of a tester: only the `last` answer is known, if any.
    mutating func start(with last: AccountPlan? = nil) {
        plan = last
        answered = false
        failed = false
    }

    /// The API is asked; answers the ask's number for `ends`.
    mutating func ask() -> Int {
        asks += 1
        asking = true
        failed = false
        return asks
    }

    /// The ask `number` is over; false where a newer one overtook it, whose answer comes yet.
    mutating func ends(_ number: Int) -> Bool {
        guard number == asks else { return false }
        asking = false
        return true
    }

    /// The API's answer, or nil where it gave none: the plan known stays then.
    mutating func take(_ read: AccountPlan?, expired: Bool) {
        if let read {
            plan = read
            answered = true
        } else {
            // An expired sign-in is said as such (`Account.signInExpired`), never as an API that did not answer (v1.8 с-1).
            failed = !expired
        }
    }
}
