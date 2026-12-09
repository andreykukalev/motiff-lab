import SwiftUI

/// Settings · About's licences (v1.12, plan item 7; More's small print until then): what the app plays, draws and writes
/// with, and what Motiff Lab's scan server runs, each with its authors and its licence, whose name links to the licence's
/// full text (CC BY 3.0 asks for the piano's credit, MIT and the LGPL for theirs, the LGPL also for how Motiff Lab builds and
/// patches Verovio, the AGPL for the server's source, on `develop`, where the server of four engines is). The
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

    /// The works in the order the player meets them: the sounds, the notes drawn, the faces, the pieces the app carries,
    /// then the scan server's.
    static func entries(_ text: UIText) -> [Entry] {
        let shortened = text["credit.shortened"]
        return [
            Entry(name: text["credit.piano"], markdown: "[Salamander Grand Piano V3](https://archive.org/details/SalamanderGrandPianoV3) \(text["credit.by"]) Alexander Holm, [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/), \(shortened)"),
            Entry(name: text["credit.guitar"], markdown: "Steel String Guitar \(text["credit.from"]) [MuseScore_General](https://ftp.osuosl.org/pub/musescore/soundfont/MuseScore_General/), \(text["credit.samples"]) FluidR3, \(text["credit.authors"]) Frank Wen, Michael Cowgill, S. Christian Collins, [MIT](https://opensource.org/license/mit), \(shortened)"),
            Entry(name: text["credit.engraving"], markdown: "[Verovio](https://www.verovio.org) 6.3.0, [LGPL 3.0](https://www.gnu.org/licenses/lgpl-3.0.html), [\(text["credit.source"])](https://github.com/rism-digital/verovio/tree/version-6.3.0), [\(text["credit.verovioBuild"])](https://github.com/andreykukalev/motiff-lab/tree/develop/src/ipad/Verovio)."),
            Entry(name: text["credit.fonts"], markdown: "[Source Sans 3](https://github.com/adobe-fonts/source-sans), [Source Serif 4](https://github.com/adobe-fonts/source-serif), Adobe; \(text["credit.musicFonts"]) [Bravura](https://github.com/steinbergmedia/bravura), Steinberg; [Leipzig](https://github.com/rism-digital/leipzig), Etienne Darbellay, Jean-François Marti, Laurent Pugin; [Leland](https://github.com/MuseScoreFonts/Leland), MuseScore; [SIL Open Font License 1.1](https://openfontlicense.org/open-font-license-official-text/)."),
            starterEntry(text),
            Entry(name: text["credit.scanServer"], markdown: "homr, Audiveris: [GNU AGPL 3.0](https://www.gnu.org/licenses/agpl-3.0.html); Transcoda: \(text["credit.code"]) [GNU AGPL 3.0](https://www.gnu.org/licenses/agpl-3.0.html), \(text["credit.weights"]) [CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/); copisteria: [Apache 2.0](https://www.apache.org/licenses/LICENSE-2.0); Transkun: [MIT](https://opensource.org/license/mit); [\(text["credit.serverSource"])](https://github.com/andreykukalev/motiff-lab/tree/develop/src/backend/omr#licence)."),
        ]
    }

    /// The pieces the app carries (v1.17, «Начать с классики»; `StarterPieces`): each linked to its edition's page, then
    /// their licences, each once, linked to its text.
    static func starterEntry(_ text: UIText) -> Entry {
        let pieces = StarterPieces.all.map { "[\($0.title.of(text.language))](\($0.source.url.absoluteString))" }.joined(separator: "; ")
        var licences: [String] = []
        for piece in StarterPieces.all {
            let licence = "[\(piece.source.licence)](\(piece.source.licenceUrl.absoluteString))"
            if !licences.contains(licence) { licences.append(licence) }
        }
        return Entry(name: text["credit.starter"], markdown: "\(text["credit.mutopia"]): \(pieces). \(licences.joined(separator: ", ")).")
    }

    /// The Markdown's links made live; the words as they are if it cannot be read.
    static func linked(_ markdown: String) -> AttributedString {
        (try? AttributedString(markdown: markdown)) ?? AttributedString(markdown)
    }
}
