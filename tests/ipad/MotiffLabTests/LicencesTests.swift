import XCTest
@testable import MotiffLab

/// Settings · About's licences (v1.12 plan item 7, E-settings-8; More's small print until then): every work the app and
/// its scan server use is named with its licence, and each licence's name links to its full text, in both languages.
@MainActor
final class LicencesTests: XCTestCase {
    /// The licences' full texts and the sources the licences ask for, each a link of some entry.
    private static let reachable = [
        "https://creativecommons.org/licenses/by/3.0/",
        "https://opensource.org/license/mit",
        "https://www.gnu.org/licenses/lgpl-3.0.html",
        "https://github.com/rism-digital/verovio/tree/version-6.3.0",
        "https://github.com/andreykukalev/motiff-lab/tree/develop/src/ipad/Verovio",
        "https://openfontlicense.org/open-font-license-official-text/",
        "https://www.gnu.org/licenses/agpl-3.0.html",
        "https://creativecommons.org/licenses/by-nc/4.0/",
        "https://www.apache.org/licenses/LICENSE-2.0",
        "https://github.com/andreykukalev/motiff-lab/tree/develop/src/backend/omr#licence",
        // «Начать с классики» (v1.17): the public domain the Mutopia editions are in, and an edition's page.
        "https://creativecommons.org/licenses/publicdomain/",
        "https://www.mutopiaproject.org/cgibin/piece-info.cgi?id=75",
    ]

    func testEveryLicenceIsNamedAndLinksToItsFullText() {
        for language in UIText.languages {
            let text = UIText(language: language)
            let entries = Licences.entries(text)
            XCTAssertEqual(entries.count, 6, "\(language): the piano, the guitar, the engraving, the fonts, the pieces in the app, the scan server")
            var links: Set<String> = []
            for entry in entries {
                XCTAssertFalse(entry.name.isEmpty || entry.name.hasPrefix("credit."), "\(language): \(entry.name) is a text")
                XCTAssertFalse(entry.markdown.contains("credit."), "\(language): every joining word is a text: \(entry.markdown)")
                let shown = Licences.linked(entry.markdown)
                XCTAssertFalse(String(shown.characters).contains("]("), "\(language): read as Markdown: \(entry.markdown)")
                for run in shown.runs {
                    if let link = run.link { links.insert(link.absoluteString) }
                }
            }
            XCTAssertEqual(links.intersection(Self.reachable), Set(Self.reachable), "\(language): a licence's full text is not linked")
        }
        XCTAssertEqual(UIText(language: "ru")["about.licences"], "Лицензии")
        XCTAssertEqual(UIText(language: "ru")["credit.scanServer"], "Сервер распознавания Motiff Lab")
    }
}
