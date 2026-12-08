import SwiftUI

/// «Начать с классики» (v1.17, #62): the pieces the app carries (`StarterPieces`), each a card with its title, composer
/// and years, period and level, and ⓘ «Об источнике»; a tap adds a copy to the library and opens it, or opens the copy
/// already there, marked «В библиотеке» (`LibraryModel.openStarter`). The first-launch page shows it under «К Элизе»,
/// «Вся библиотека» while it holds fewer than `quietFrom` pieces; «Добавить пьесу»'s menu lists them always
/// (`StarterMenu`). Its heading is a title on the first-launch page, as the page's others, and an overline in «Вся
/// библиотека», as «Продолжить».
struct StarterShelf: View {
    let text: UIText
    let pieces: [StarterPiece]
    /// On the first-launch page: its heading a title.
    var large = false
    let added: (StarterPiece) -> Bool
    let open: (StarterPiece) -> Void

    /// From this many pieces in the library the shelf is quiet in «Вся библиотека», reached from the menu only.
    static let quietFrom = 5
    /// A card at its narrowest (E-starter-8): four to a row on an 11-inch iPad, two on an iPad mini's portrait, one at the largest
    /// Dynamic Type sizes; a layout measure, as the first-launch page's cards' (`FirstPiecePage.cardWidth`).
    private static let cardWidth: CGFloat = 200

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-3")) {
            if large {
                Text(text["starter.title"]).dsType(.title).foregroundStyle(Color.ds("ink")).accessibilityAddTraits(.isHeader)
            } else {
                Text(text["starter.title"]).overline().accessibilityAddTraits(.isHeader)
            }
            Text(text["starter.line"])
                .dsType(.body)
                .foregroundStyle(Color.ds("ink-2"))
                .fixedSize(horizontal: false, vertical: true)
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: Self.cardWidth), spacing: CGFloat.ds("s-4"), alignment: .top)],
                alignment: .leading, spacing: CGFloat.ds("s-4")
            ) {
                ForEach(pieces) { piece in
                    StarterCard(piece: piece, added: added(piece), text: text) { open(piece) }
                }
            }
        }
    }
}

/// One piece the app carries as a card: what it is, «В библиотеке» once a copy is there, and ⓘ beside it.
private struct StarterCard: View {
    let piece: StarterPiece
    let added: Bool
    let text: UIText
    let open: () -> Void
    @State private var about = false

    var body: some View {
        HStack(alignment: .top, spacing: CGFloat.ds("s-2")) {
            Button(action: open) {
                VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
                    Text(piece.title.of(text.language))
                        .dsType(.bodyStrong)
                        .foregroundStyle(Color.ds("ink"))
                    Text("\(piece.composer.of(text.language)) · \(piece.years)")
                        .dsType(.body)
                        .foregroundStyle(Color.ds("ink-2"))
                    Text("\(text["starter.period.\(piece.period)"]) · \(text["starter.level.\(piece.level)"])")
                        .dsType(.caption)
                        .foregroundStyle(Color.ds("ink-2"))
                    if added {
                        Label {
                            Text(text["starter.added"])
                        } icon: {
                            Icon(name: "check", size: CGFloat.ds("icon-s"))
                        }
                        .dsType(.caption)
                        .foregroundStyle(Color.ds("ink-2"))
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint(text[added ? "starter.openCopyHint" : "starter.addHint"])
            .accessibilityIdentifier("ml-starter-\(piece.id)")
            Button {
                about = true
            } label: {
                Icon(name: "info", size: CGFloat.ds("icon-m"))
                    .frame(width: CGFloat.ds("h-touch"), height: CGFloat.ds("h-touch"))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Color.ds("ink-2"))
            .accessibilityLabel(text["starter.about"])
            .accessibilityValue(piece.title.of(text.language))
            .accessibilityIdentifier("ml-starter-about-\(piece.id)")
            // E-starter-6: the edition and its licence, over the card, never a sheet.
            .popover(isPresented: $about) {
                StarterSource(piece: piece, text: text)
                    .padding(CGFloat.ds("s-4"))
                    .frame(width: StarterSource.width, alignment: .leading)
                    .presentationCompactAdaptation(.popover)
            }
        }
        .padding(CGFloat.ds("s-4"))
        .background(Color.ds("surface-2"), in: RoundedRectangle(cornerRadius: CGFloat.ds("r-m")))
        .overlay(RoundedRectangle(cornerRadius: CGFloat.ds("r-m")).strokeBorder(Color.ds("hairline")))
    }
}

/// «Об источнике»: the edition the notes come from, the printed one it is based on, who typeset it, its licence linked to
/// its text, and the edition's page. The names are the edition's own, in both languages.
struct StarterSource: View {
    let piece: StarterPiece
    let text: UIText

    /// The popover's width, as the pen's layers' (`PenLayersButton`): a layout measure.
    static let width: CGFloat = 320

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            Text(text["starter.about"]).overline().accessibilityAddTraits(.isHeader)
            Text(piece.title.of(text.language))
                .dsType(.bodyStrong)
                .foregroundStyle(Color.ds("ink"))
                .fixedSize(horizontal: false, vertical: true)
            ForEach(Self.facts(piece.source, text)) { fact in
                VStack(alignment: .leading, spacing: 0) {
                    Text(fact.label).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                    Text(fact.value).dsType(.label).foregroundStyle(Color.ds("ink")).textSelection(.enabled)
                }
                .accessibilityElement(children: .combine)
            }
            Link(destination: piece.source.licenceUrl) {
                Text("\(text["starter.licence"]): \(piece.source.licence)").dsType(.label)
            }
            Link(destination: piece.source.url) {
                Text(text["starter.page"]).dsType(.label)
            }
        }
        .tint(Color.ds("accent"))
    }

    /// One fact of the edition: its label and value.
    struct Fact: Identifiable, Equatable {
        let label: String
        let value: String

        var id: String { label }
    }

    /// The edition's facts in order; the printed edition left out when Mutopia names none.
    static func facts(_ source: StarterPiece.Source, _ text: UIText) -> [Fact] {
        let all = [
            Fact(label: text["starter.edition"], value: source.edition),
            Fact(label: text["starter.basedOn"], value: source.basedOn),
            Fact(label: text["starter.typesetBy"], value: source.typesetBy),
        ]
        return all.filter { !$0.value.isEmpty }
    }
}

/// «Начать с классики» in «Добавить пьесу»'s menu (v1.17): the pieces the app carries but the example, which the menu
/// names on its own just before, each by its title and composer; always there, however many pieces the library holds.
struct StarterMenu: View {
    let text: UIText
    let open: (StarterPiece) -> Void

    var body: some View {
        Menu {
            ForEach(StarterPieces.others) { piece in
                Button {
                    open(piece)
                } label: {
                    Text(piece.title.of(text.language))
                    Text(piece.composer.of(text.language))
                }
            }
        } label: {
            Label(text["starter.title"], image: Icon.asset("notes"))
        }
    }
}
