import SwiftUI

/// The edition and licence of a piece the app carries (brief 4.1.8; canvas B-99: «издание и лицензия в сведениях»): the
/// edition and what it was made from, who typeset it, the licence linked to its text and the edition's page.
struct PolkaLibraryEdition: View {
    let source: StarterPiece.Source
    let text: UIText

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            Text(text.format("polkaLibrary.source.edition", source.edition, source.basedOn, source.typesetBy))
                .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.ink)
                .fixedSize(horizontal: false, vertical: true)
                .polkaPlate()
            PolkaLicenceLinks(licence: source.licence, licencePage: source.licenceUrl, page: source.url, pageTitle: text["polkaLibrary.source.page"], text: text)
        }
        .polkaFieldNamed(text["polkaLibrary.source"])
    }
}

/// A work's licence, linked to its text, and its page, named `pageTitle`; one under the other where a line has no room for both.
struct PolkaLicenceLinks: View {
    let licence: String
    let licencePage: URL
    let page: URL
    let pageTitle: String
    let text: UIText

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaSpace.md) { links }
            VStack(alignment: .leading, spacing: 0) { links }
        }
        .buttonStyle(.polka(.text))
        .polkaTextButtonAtColumnStart()
    }

    @ViewBuilder private var links: some View {
        Link(text.format("polkaLibrary.source.licence", licence), destination: licencePage)
        Link(pageTitle, destination: page)
    }
}
