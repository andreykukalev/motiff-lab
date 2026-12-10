import UIKit
import XCTest

@testable import MotiffLab

/// SET-05 and SET-03 as 1.17 changed them (docs/ux-baseline.md; the plan of 1.17 «Перед 2.0», items 2 and 3, Andrei's «поищи
/// ещё, что осталось, и доделай» of 2026-12-08 09:28 UTC; built by the lane starter, #972): «Написать о проблеме» in Settings
/// · «О приложении», a letter with the build and the iPad and nothing of the player's, and the licences naming the pieces
/// the app carries, in Russian. Mail's letter, the sheet without Mail and the clipboard are the device's.
@MainActor
final class AboutBaselineTests: XCTestCase {
    private let russian = UIText(language: "ru")

    /// SET-05: the subject «Motiff Lab {версия}: проблема», a line for the player's words, then the version, the commit,
    /// iPadOS, the model's identifier and the interface's language, nothing else; no recipient while the support address
    /// is not set; without Mail «Скопировать» copies the subject and the letter.
    func testSET05ReportAProblemSaysTheBuildAndTheIPadOnly() {
        XCTAssertEqual([russian["report.title"], russian["report.copy"], russian["report.copied"]],
                       ["Написать о проблеме", "Скопировать", "Скопировано"])
        let build = BuildInfo(version: "v1.17", commit: "1a2b3c4", built: nil)
        let report = ProblemReport.make(russian, build: build, system: "18.2", model: "iPad14,1", address: "")
        XCTAssertNil(report.recipient, "no address set: none invented")
        XCTAssertEqual(report.subject, "Motiff Lab v1.17: проблема")
        XCTAssertEqual(report.body, "Что случилось? Опишите здесь:\n\n\n\n—\nВерсия: v1.17\nКоммит: 1a2b3c4\niPadOS 18.2\n"
                       + "Устройство: iPad14,1\nЯзык интерфейса: ru\n", "the build and the iPad, nothing of the pieces or files")
        XCTAssertEqual(SupportContact.address, "", "one address, empty until Andrei names it")
        XCTAssertEqual(ProblemReportSheet.copied(report), "Motiff Lab v1.17: проблема\n\n\(report.body)", "«Скопировать»")
        XCTAssertNotEqual(ProblemReport.deviceModel(), UIDevice.current.name, "the model, never the name the player gave the iPad")
    }

    /// SET-03 (1.17): «Лицензии» name «Пьесы в приложении» after the fonts, each piece linked to its edition's page, and
    /// the public domain they are in.
    func testSET03TheLicencesNameThePiecesTheAppCarries() {
        let names = Licences.entries(russian).map(\.name)
        let pieces = Licences.starterEntry(russian)
        XCTAssertEqual(pieces.name, "Пьесы в приложении")
        XCTAssertEqual(names, ["credit.piano", "credit.guitar", "credit.engraving", "credit.fonts", "credit.starter", "credit.scanServer"].map { russian[$0] })
        let links = Set(Licences.linked(pieces.markdown).runs.compactMap { $0.link?.absoluteString })
        for piece in StarterPieces.all {
            XCTAssertTrue(links.contains(piece.source.url.absoluteString), piece.id)
        }
        XCTAssertTrue(links.contains("https://creativecommons.org/licenses/publicdomain/"), "the public domain, linked")
    }
}
