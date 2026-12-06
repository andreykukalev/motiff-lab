import SwiftUI

/// Settings · About's licences (v1.12, plan item 7; More's small print until then): what the app plays, draws and writes
/// with, and what Motiff Lab's scan server runs, each with its authors and its licence, whose name links to the licence's
/// full text (CC BY 3.0 asks for the piano's credit, MIT and the LGPL for theirs, the AGPL for the server's source). The
/// names of works and licences are their own, in both languages; only the joining words are texts. Nothing else here.
struct Licences: View {
    /// One work: what it is for the player («Фортепиано») and, in Markdown with links, what it is, by whom, under which
    /// licence.
    struct Entry: Equatable {
        let name: String
        let markdown: String
    }

    let text: UIText

    var body: some View {
        let entries = Self.entries(text)
        VStack(alignment: .leading, spacing: CGFloat.ds("s-3")) {
            Text(text["about.licences"]).overline().accessibilityAddTraits(.isHeader)
            Text(text["about.licencesHow"])
                .dsType(.caption)
                .foregroundStyle(Color.ds("ink-2"))
                .fixedSize(horizontal: false, vertical: true)
            ForEach(entries.indices, id: \.self) { index in
                VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
                    Text(entries[index].name).dsType(.label).foregroundStyle(Color.ds("ink-2"))
                    Text(Self.linked(entries[index].markdown))
                        .dsType(.label)
                        .foregroundStyle(Color.ds("ink"))
                        .tint(Color.ds("accent"))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    /// The works in the order the player meets them: the sounds, the notes drawn, the faces, then the scan server's.
    static func entries(_ text: UIText) -> [Entry] {
        let shortened = text["credit.shortened"]
        return [
            Entry(name: text["credit.piano"], markdown: "[Salamander Grand Piano V3](https://archive.org/details/SalamanderGrandPianoV3) \(text["credit.by"]) Alexander Holm, [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/), \(shortened)"),
            Entry(name: text["credit.guitar"], markdown: "Steel String Guitar \(text["credit.from"]) [MuseScore_General](https://ftp.osuosl.org/pub/musescore/soundfont/MuseScore_General/), \(text["credit.samples"]) FluidR3, \(text["credit.authors"]) Frank Wen, Michael Cowgill, S. Christian Collins, [MIT](https://opensource.org/license/mit), \(shortened)"),
            Entry(name: text["credit.engraving"], markdown: "[Verovio](https://www.verovio.org) 6.3.0, [LGPL 3.0](https://www.gnu.org/licenses/lgpl-3.0.html), [\(text["credit.source"])](https://github.com/rism-digital/verovio/tree/version-6.3.0)."),
            Entry(name: text["credit.fonts"], markdown: "[Source Sans 3](https://github.com/adobe-fonts/source-sans), [Source Serif 4](https://github.com/adobe-fonts/source-serif), Adobe, [SIL Open Font License 1.1](https://openfontlicense.org/open-font-license-official-text/)."),
            Entry(name: text["credit.scanServer"], markdown: "homr, Audiveris, Transcoda: [GNU AGPL 3.0](https://www.gnu.org/licenses/agpl-3.0.html); copisteria: [Apache 2.0](https://www.apache.org/licenses/LICENSE-2.0); Transkun: [MIT](https://opensource.org/license/mit); [\(text["credit.serverSource"])](https://github.com/andreykukalev/motiff-lab/tree/main/src/backend/omr#licence)."),
        ]
    }

    /// The Markdown's links made live; the words as they are if it cannot be read.
    static func linked(_ markdown: String) -> AttributedString {
        (try? AttributedString(markdown: markdown)) ?? AttributedString(markdown)
    }
}
