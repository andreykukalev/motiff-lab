import SwiftUI

/// The pieces the app carries (brief 4.1.8, 6.4, 6.8.7 «Первый запуск»; kit rules, «Пьесы из набора приложения»; canvas
/// B-99, L2-03, IN-43, IN-45), rows of the library's sheet: «Классика», all of them by composer; on the first launch the
/// library's page, «Пять пьес, чтобы начать», Für Elise first with «Начать с неё»; while the library holds fewer pieces
/// than the app carries, those not added yet under the list. Each says its composer with the years of their life, its
/// period and its level, and at its end «+ Добавить», or «Открыть» for one here already. A tap on the row or on its button
/// adds a copy tagged «Классика» and opens it (`LibraryModel.openStarter`; a copy already here opens instead).
struct PolkaLibraryStarters: View {
    enum Place { case classics, first, more }

    let pieces: [StarterPiece]
    let place: Place
    let compact: Bool
    /// The file of a piece's copy in the library, and the one opened last.
    let copy: (StarterPiece) -> URL?
    let open: URL?
    let openRow: PolkaLibraryOpenRow
    let text: UIText
    let act: (StarterPiece) -> Void

    /// «Классика» as its section lists it: by composer, in the order the library lists composers.
    static func byComposer(_ pieces: [StarterPiece], language: String) -> [StarterPiece] {
        pieces.sorted {
            LibraryShelf.compareComposers($0.composer.of(language), $1.composer.of(language), locale: Locale(identifier: language)) == .orderedAscending
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if place != .classics {
                Text(text[place == .first ? "polkaLibrary.starters.title" : "polkaLibrary.starters.more"])
                    .polkaText(place == .first ? PolkaType.display : PolkaType.titlePanel)
                    .foregroundStyle(PolkaColor.ink)
                    .accessibilityAddTraits(.isHeader)
                Text(text["polkaLibrary.starters.line"]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted)
                    .padding(.vertical, PolkaSpace.sm)
            }
            PolkaLibraryColumnHeads(first: text["polkaLibrary.column.piece"],
                                    columns: compact ? [] : [.init(name: text["polkaLibrary.column.level"], width: PolkaLibraryMeasure.levelColumn)],
                                    side: PolkaLibraryMeasure.addWidth + PolkaSpace.sm)
            ForEach(pieces) { row($0) }
        }
    }

    private func row(_ piece: StarterPiece) -> some View {
        let title = piece.title.of(text.language)
        let composer = piece.composer.of(text.language)
        let level = text["polkaLibrary.starter.level." + piece.level]
        let file = copy(piece)
        let isOpen = file != nil && file == open
        let begins = place == .first && piece.file == OpenPiece.exampleFileName
        let kind = [piece.years, text["polkaLibrary.starter.period." + piece.period]] + (compact ? [level] : [])
        return PolkaLibraryRowFrame(place: PolkaLibraryRowPlace(first: piece.id == pieces.first?.id, last: piece.id == pieces.last?.id),
                                    open: isOpen, height: PolkaLibraryMeasure.starterRow,
                                    spoken: text.format("polkaLibrary.row.spoken", title, composer),
                                    described: (kind + (compact ? [] : [level]) + (isOpen ? [text["polkaLibrary.open"]] : [])).joined(separator: ", "),
                                    hint: file == nil ? text["polkaLibrary.starters.line"] : "", act: { act(piece) }) {
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: PolkaSpace.xxs) {
                    HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.sm) {
                        Text(title).polkaText(PolkaType.cardTitle).foregroundStyle(PolkaColor.ink).lineLimit(2)
                        if isOpen { PolkaLibraryOpenPill(words: text["polkaLibrary.open"]) }
                    }
                    Text(([composer] + kind).joined(separator: PolkaLibraryFactsWords.separator))
                        .polkaText(PolkaType.cardKey).foregroundStyle(PolkaColor.textMuted).lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if !compact {
                    Text(level).polkaText(PolkaType.tempoShare).foregroundStyle(PolkaColor.text2)
                        .frame(width: PolkaLibraryMeasure.levelColumn, alignment: .leading)
                }
            }
        } side: {
            Button { act(piece) } label: { label(begins: begins, here: file != nil).frame(minWidth: PolkaLibraryMeasure.addWidth) }
                .buttonStyle(.polka(begins ? .main : .normal, place: .panel, sides: 0))
                .accessibilityLabel(begins ? text["polkaLibrary.starter.begin"]
                    : text.format(file == nil ? "polkaLibrary.starter.add.spoken" : "polkaLibrary.starter.open.spoken", title))
                .padding(.leading, PolkaSpace.sm)
                .padding(.trailing, PolkaSpace.sm - PolkaSpace.xxs)
        } foot: { EmptyView() }
        .modifier(PolkaLibraryRowInView(row: isOpen ? openRow : nil))
    }

    @ViewBuilder private func label(begins: Bool, here: Bool) -> some View {
        if begins {
            Text(text["polkaLibrary.starter.begin"])
        } else if here {
            Text(text["polkaLibrary.starter.open"])
        } else {
            Label { Text(text["polkaLibrary.starter.add"]) } icon: { PolkaIcon(.plus, size: PolkaMeasure.iconMedium) }
        }
    }
}

/// Under the pieces on the first launch (canvas B-99): «Добавить свои ноты», «Загрузить сохранённые онлайн» and the
/// line that it needs the sign-in. Signed in with pieces saved online that are not here, it gets them; signed out it
/// cannot act and the line says why.
struct PolkaLibraryFirstWays: View {
    let signedIn: Bool
    let online: Int
    let text: UIText
    let add: () -> Void
    let getOnline: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            HStack(spacing: PolkaSpace.md) {
                Button(action: add) {
                    Label { Text(text["polkaLibrary.addOwn"]) } icon: { PolkaIcon(.plus, size: PolkaMeasure.iconMedium) }
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.polka(.normal))
                if !signedIn || online > 0 {
                    Button(action: getOnline) {
                        Label { Text(text["polkaLibrary.getOnline"]) } icon: { PolkaIcon(.cloud, size: PolkaMeasure.iconMedium) }
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.polka(.normal))
                    .polkaUnavailable(signedIn ? nil : text["polkaLibrary.getOnline.signIn"])
                }
            }
            if !signedIn {
                Text(text["polkaLibrary.getOnline.signIn"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
            }
        }
    }
}
