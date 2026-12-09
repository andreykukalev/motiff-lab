import XCTest
@testable import MotiffLab

/// «Написать о проблеме» (v1.17 plan item 3, E-report-1 to E-report-3): the letter's subject and its words in both
/// languages, the build and the iPad it runs on and nothing else, and no recipient while the support address is not set.
@MainActor
final class ProblemReportTests: XCTestCase {
    private let build = BuildInfo(version: "v1.17", commit: "1a2b3c4", built: nil)

    func testTheLetterSaysTheBuildAndTheIPadOnly() {
        let report = ProblemReport.make(UIText(language: "ru"), build: build, system: "18.2", model: "iPad14,1", address: "")
        XCTAssertNil(report.recipient, "no address set: none invented")
        XCTAssertEqual(report.subject, "Motiff Lab v1.17: проблема")
        XCTAssertEqual(report.body, """
            Что случилось? Опишите здесь:



            —
            Версия: v1.17
            Коммит: 1a2b3c4
            iPadOS 18.2
            Устройство: iPad14,1
            Язык интерфейса: ru

            """)

        let english = ProblemReport.make(UIText(language: "en"), build: BuildInfo(version: "1.17 (5) · dev", commit: "", built: nil), system: "17.6", model: "iPad13,18", address: " help@example.org ")
        XCTAssertEqual(english.recipient, "help@example.org")
        XCTAssertEqual(english.subject, "Motiff Lab 1.17 (5) · dev: a problem")
        XCTAssertTrue(english.body.hasPrefix("What happened? Describe it here:\n"))
        XCTAssertFalse(english.body.contains("Commit"), "a build from Xcode alone has no commit, and no line for it")
        XCTAssertTrue(english.body.hasSuffix("Version: 1.17 (5) · dev\niPadOS 17.6\nDevice: iPad13,18\nInterface language: en\n"))
    }

    /// The support address is the lead's to set before a release; until then it is empty (the brief of 1.17).
    func testTheSupportAddressIsOneConstantStillEmpty() {
        XCTAssertEqual(SupportContact.address, "")
        XCTAssertNil(ProblemReport.make(UIText(language: "en")).recipient)
    }

    /// Without Mail: «Скопировать» puts the address when there is one, the subject and the letter on the clipboard.
    func testWhatIsCopiedWithoutMail() {
        let none = ProblemReport(recipient: nil, subject: "Motiff Lab v1.17: проблема", body: "Что случилось?\n")
        XCTAssertEqual(ProblemReportSheet.copied(none), "Motiff Lab v1.17: проблема\n\nЧто случилось?\n")
        let addressed = ProblemReport(recipient: "help@example.org", subject: "S", body: "B")
        XCTAssertEqual(ProblemReportSheet.copied(addressed), "help@example.org\nS\n\nB")
    }

    /// The model's identifier, not the iPad's name, which may be the player's own.
    func testTheDeviceIsItsModelsIdentifier() {
        let model = ProblemReport.deviceModel()
        XCTAssertFalse(model.isEmpty)
        XCTAssertFalse(model.contains(" "), "an identifier such as iPad14,1: \(model)")
        XCTAssertNotEqual(model, UIDevice.current.name)
    }
}
