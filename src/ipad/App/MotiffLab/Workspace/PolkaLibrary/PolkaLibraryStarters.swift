import SwiftUI

/// The pieces the app carries (brief 4.1.8, 6.4, 6.8.7 «Первый запуск»; canvas B-99, L2-03; kit rules, «Пьесы из набора
/// приложения»): on the first launch the library's page, «Пять пьес, чтобы начать», Für Elise first with «Начать с неё»;
/// while the library holds fewer pieces than the app carries, those not added yet stay under the list, under their own
/// heading. Each is the library's card: its title, its composer with the key and meter music-core reads from the piece's
/// own file (`PolkaLibraryFacts`), its years, period and level, and at its end «+ Добавить» 44 high. A tap on the card or
/// on «Добавить» adds a copy tagged «Классика» and opens it (`LibraryModel.openStarter`; a copy already here opens
/// instead). Below them on the first launch: «Добавить свои ноты» and «Загрузить сохранённые онлайн», which needs the
/// sign-in and says so.
struct PolkaLibraryStarters: View {
    let pieces: [StarterPiece]
    let first: Bool
    let text: UIText
    let open: (StarterPiece) -> Void
    @EnvironmentObject private var facts: PolkaLibraryFacts

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            Text(text[first ? "polkaLibrary.starters.title" : "polkaLibrary.starters.more"])
                .polkaText(first ? PolkaType.display : PolkaType.titlePanel)
                .foregroundStyle(PolkaColor.ink)
                .accessibilityAddTraits(.isHeader)
            Text(text["polkaLibrary.starters.line"]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted)
                .padding(.bottom, PolkaSpace.xs)
            ForEach(pieces) { piece in
                card(piece, begin: first && piece.file == OpenPiece.exampleFileName)
            }
        }
        .task(id: pieces.map(\.id)) { await facts.wantStarters(pieces) }
    }

    private func card(_ piece: StarterPiece, begin: Bool) -> some View {
        let title = piece.title.of(text.language)
        let composer = piece.composer.of(text.language)
        let key = PolkaLibraryFactsWords.line(facts.starters[piece.id])
        let kind = text.format("polkaLibrary.starter.kind", piece.years, text["polkaLibrary.starter.period." + piece.period],
                               text["polkaLibrary.starter.level." + piece.level])
        return PolkaLibraryCardFrame(spoken: text.format("polkaLibrary.row.spoken", title, composer),
                                     described: [key, kind].compactMap { $0 }.joined(separator: ", "),
                                     hint: text["polkaLibrary.starters.line"], open: { open(piece) }) {
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                Text(title).polkaText(PolkaType.cardTitle).foregroundStyle(PolkaColor.ink).lineLimit(2)
                (Text(composer).font(PolkaType.cardComposer.font).foregroundStyle(PolkaColor.text2)
                    + Text(verbatim: key.map { PolkaLibraryFactsWords.separator + $0 } ?? "").font(PolkaType.caption.font)
                        .foregroundStyle(PolkaColor.textMuted))
                    .lineLimit(2)
                Text(kind).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } side: {
            Button { open(piece) } label: {
                if begin {
                    Text(text["polkaLibrary.starter.begin"])
                } else {
                    Label { Text(text["polkaLibrary.starter.add"]) } icon: { PolkaIcon(.plus, size: PolkaMeasure.iconMedium) }
                }
            }
            .buttonStyle(.polka(begin ? .main : .normal, place: .panel))
            .accessibilityLabel(begin ? text["polkaLibrary.starter.begin"] : text.format("polkaLibrary.starter.add.spoken", title))
            .padding(.trailing, PolkaSpace.sm)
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
