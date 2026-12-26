import XCTest

@testable import MotiffLab

/// The plan and the number of pieces online shown from the API's last answer until it answers now (#1389, E-account-18,
/// E-account-19).
@MainActor
final class LastAnswersTests: XCTestCase {
    private let pro = Data(#"{"plan":"pro","tester":false,"features":{"scan":true}}"#.utf8)

    private func defaults() throws -> UserDefaults {
        let name = "last-answers-\(UUID().uuidString)"
        addTeardownBlock { UserDefaults.standard.removePersistentDomain(forName: name) }
        return try XCTUnwrap(UserDefaults(suiteName: name))
    }

    func testWhatWasAnsweredIsKnownAgainToThatAccountInThatEnvironmentOnly() throws {
        let defaults = try defaults()
        let anna = LastAnswers(defaults: defaults, account: "anna", environment: .main)
        XCTAssertNil(anna.plan)
        XCTAssertNil(anna.pieces)
        let listed = Date(timeIntervalSince1970: 1_000_000)
        anna.keep(plan: pro)
        anna.keep(pieces: 214, listed: listed)

        let again = LastAnswers(defaults: defaults, account: "anna", environment: .main)
        XCTAssertEqual(again.plan, AccountPlan.read(pro))
        XCTAssertEqual(again.pieces?.count, 214)
        XCTAssertEqual(again.pieces?.listed, listed)
        for other in [LastAnswers(defaults: defaults, account: "anna", environment: .test),
                      LastAnswers(defaults: defaults, account: "boris", environment: .main),
                      LastAnswers(defaults: defaults, account: nil, environment: .main)] {
            XCTAssertNil(other.plan)
            XCTAssertNil(other.pieces)
        }
    }

    func testAnAccountSignedOutLeavesNothingInEitherEnvironment() throws {
        let defaults = try defaults()
        for environment in ServerEnvironment.allCases {
            for account in ["anna", "boris"] {
                LastAnswers(defaults: defaults, account: account, environment: environment).keep(plan: pro)
                LastAnswers(defaults: defaults, account: account, environment: environment).keep(pieces: 3, listed: Date())
            }
        }
        LastAnswers.forget("anna", in: defaults)
        for environment in ServerEnvironment.allCases {
            XCTAssertNil(LastAnswers(defaults: defaults, account: "anna", environment: environment).plan)
            XCTAssertNil(LastAnswers(defaults: defaults, account: "anna", environment: environment).pieces)
            XCTAssertNotNil(LastAnswers(defaults: defaults, account: "boris", environment: environment).plan)
        }
    }

    /// The plan known stays over an ask that failed, and is asked again until it is answered.
    func testTheLastPlanStandsUntilTheApiAnswers() {
        let free = AccountPlan(plan: .free, isTester: false, chosen: nil, features: [])
        var told = PlanTold()
        told.start(with: AccountPlan.read(pro))
        XCTAssertEqual(told.plan?.isPro, true)
        XCTAssertFalse(told.answered, "the last answer is no answer now")

        XCTAssertTrue(told.ends(told.ask()))
        told.take(nil, expired: false)
        XCTAssertEqual(told.plan?.isPro, true)
        XCTAssertTrue(told.failed)
        XCTAssertFalse(told.answered)

        let overtaken = told.ask()
        let latest = told.ask()
        XCTAssertTrue(told.asking)
        XCTAssertFalse(told.failed)
        XCTAssertFalse(told.ends(overtaken))
        XCTAssertTrue(told.asking, "the latest is still asked")
        XCTAssertTrue(told.ends(latest))
        told.take(free, expired: false)
        XCTAssertEqual(told.plan, free)
        XCTAssertTrue(told.answered)

        told.start()
        XCTAssertNil(told.plan)
        XCTAssertFalse(told.answered)
        XCTAssertTrue(told.ends(told.ask()))
        told.take(nil, expired: true)
        XCTAssertFalse(told.failed, "an expired sign-in is said as such")
    }

    /// «Нет ответа» only where nothing was ever counted.
    func testTheLastNumberOfPiecesShowsWhileTheApiDoesNotAnswer() {
        let last = (count: 214, listed: Date(timeIntervalSince1970: 1_000_000))
        XCTAssertEqual(LibrarySync.Kept.unknown.shown(last: last), .pieces(214, listed: last.listed))
        XCTAssertEqual(LibrarySync.Kept.unreachable.shown(last: last), .pieces(214, listed: last.listed))
        XCTAssertEqual(LibrarySync.Kept.signInExpired.shown(last: last), .signInExpired)
        XCTAssertEqual(LibrarySync.Kept.unreachable.shown(last: nil), .unreachable)
        let now = LibrarySync.Kept.pieces(215, listed: Date(timeIntervalSince1970: 2_000_000))
        XCTAssertEqual(now.shown(last: last), now)
    }
}
