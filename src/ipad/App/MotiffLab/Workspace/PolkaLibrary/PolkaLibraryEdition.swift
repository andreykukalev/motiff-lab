import SwiftUI

/// The edition and licence of a piece the app carries (brief 4.1.8; canvas B-99: «издание и лицензия в сведениях»): the
/// edition and what it was made from, who typeset it, the licence linked to its text and the edition's page.
struct PolkaLibraryEdition: View {
    let source: StarterPiece.Source
    let text: UIText

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            Text(text["polkaLibrary.source"]).polkaText(PolkaType.labelSm).foregroundStyle(PolkaColor.textMuted)
                .accessibilityAddTraits(.isHeader)
            Text(text.format("polkaLibrary.source.edition", source.edition, source.basedOn, source.typesetBy))
                .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.ink)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: PolkaSpace.md) {
                Link(text.format("polkaLibrary.source.licence", source.licence), destination: source.licenceUrl)
                Link(text["polkaLibrary.source.page"], destination: source.url)
            }
            .buttonStyle(.polka(.text))
            .polkaTextButtonAtColumnStart()
        }
    }
}
