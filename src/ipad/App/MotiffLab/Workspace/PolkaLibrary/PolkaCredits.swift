import SwiftUI

/// What the app is built on (canvas B-138, «На чём построено»; behavior.ru.md, 4.15: the faces and their licences), read from
/// `PolkaCredits.json`: each group's works with their authors, licence and page. CC BY, MIT, the OFL, the LGPL and the AGPL ask for
/// these names. Names of works, people and licences are their own, in every language.
enum PolkaCredits {
    struct Work: Decodable, Equatable {
        let name: String
        let authors: String
        let page: URL
        let licence: String
        let licencePage: URL
        /// What the app changed in it or its licence leaves out, the end of a text's key: CC BY asks for it.
        let changed: Note?
    }

    enum Note: String, Decodable { case shortened, verovio, transcoda }

    /// The groups in the board's order; the guitar, the hearing of a recording and the code, which the board does not name, where they belong.
    enum Group: String, CaseIterable {
        case piano, guitar, engraving, fonts, pieces, hearing, code, scanServer

        /// Its works; none for `pieces`, which are `StarterPieces`.
        var works: [Work] { PolkaCredits.works[rawValue] ?? [] }
    }

    private static let works: [String: [Work]] = Bundle.main.url(forResource: "PolkaCredits", withExtension: "json")
        .flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode([String: [Work]].self, from: $0) } ?? [:]
}

/// One group of `PolkaCredits`: its row, and under it, once a touch has opened it, its works.
struct PolkaCreditsRow: View {
    let group: PolkaCredits.Group
    let text: UIText
    @State private var open = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { open.toggle() } label: {
                HStack(spacing: PolkaSpace.md) {
                    PolkaIcon(.info).foregroundStyle(PolkaColor.text2)
                    PolkaTitleAndDetail(title: text["polkaSettings.about.\(group.rawValue)"], detail: nil)
                    Spacer(minLength: 0)
                    PolkaIcon(open ? .down : .right, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.textMuted)
                }
                .polkaSettingsCell()
            }
            .buttonStyle(PolkaChoiceRowStyle(chosen: open, framed: false))
            .accessibilityValue(text[open ? "polkaSettings.about.open" : "polkaSettings.about.closed"])
            .accessibilityIdentifier("ml-settings-about-\(group.rawValue)")
            if open {
                VStack(alignment: .leading, spacing: PolkaSpace.xs) { works }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .polkaSettingsCell()
                    .background(PolkaColor.track)
            }
        }
    }

    @ViewBuilder private var works: some View {
        if group == .pieces {
            ForEach(StarterPieces.all) { piece in
                work([piece.title.of(text.language), piece.source.typesetBy], changed: nil)
                PolkaLicenceLinks(licence: piece.source.licence, licencePage: piece.source.licenceUrl, page: piece.source.url,
                                  pageTitle: text["polkaLibrary.source.page"], text: text)
            }
        } else {
            ForEach(group.works, id: \.name) { one in
                work([one.name, one.authors], changed: one.changed)
                PolkaLicenceLinks(licence: one.licence, licencePage: one.licencePage, page: one.page, pageTitle: text["polkaSettings.about.page"], text: text)
            }
        }
    }

    private func work(_ names: [String], changed: PolkaCredits.Note?) -> some View {
        PolkaTitleAndDetail(title: names.joined(separator: " · "), detail: changed.map { text["polkaSettings.about.changed.\($0.rawValue)"] })
            .fixedSize(horizontal: false, vertical: true)
    }
}
