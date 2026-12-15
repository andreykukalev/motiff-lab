import SwiftUI

/// The pieces the app carries (brief 4.1.8, 6.4, 6.8.7 «Первый запуск»; canvas B-99): on the first launch the library's
/// page, «Пять пьес, чтобы начать», Für Elise first in the selected card with «Начать с неё»; a tap adds a copy tagged
/// «Классика» and opens it (`LibraryModel.openStarter`, a copy already here opens instead). While the library holds
/// fewer pieces than the app carries, those not added yet stay under the list (brief 4.1.8), under their own heading.
/// Below them on the first launch: «Добавить свои ноты» and «Загрузить сохранённые онлайн», which needs the sign-in and
/// says so. Each card says its key and meter, as music-core reads them from the piece's own file (`PolkaLibraryFacts`),
/// and that its edition and licence are in the details of the copy added.
struct PolkaLibraryStarters: View {
    let pieces: [StarterPiece]
    let first: Bool
    let text: UIText
    let open: (StarterPiece) -> Void
    @EnvironmentObject private var facts: PolkaLibraryFacts

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            Text(text[first ? "polkaLibrary.starters.title" : "polkaLibrary.starters.more"])
                .polkaText(first ? PolkaType.display : PolkaType.titlePanel)
                .foregroundStyle(PolkaColor.ink)
                .accessibilityAddTraits(.isHeader)
            Text(text["polkaLibrary.starters.line"]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
            ForEach(pieces) { piece in
                card(piece, chosen: first && piece.file == OpenPiece.exampleFileName)
            }
        }
        .task(id: pieces.map(\.id)) { await facts.wantStarters(pieces) }
    }

    private func card(_ piece: StarterPiece, chosen: Bool) -> some View {
        Button {
            open(piece)
        } label: {
            PolkaCard(selected: chosen) {
                HStack(spacing: PolkaSpace.md) {
                    VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                        Text(piece.title.of(text.language)).polkaText(PolkaType.titleItem).foregroundStyle(PolkaColor.ink)
                        Text(text.format("polkaLibrary.starter.composer", piece.composer.of(text.language), piece.years))
                            .polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                        Text(text.format("polkaLibrary.starter.kind", text["polkaLibrary.starter.period." + piece.period],
                                         text["polkaLibrary.starter.level." + piece.level], text["polkaLibrary.starter.inDetails"]))
                            .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                    }
                    Spacer(minLength: PolkaSpace.md)
                    if let line = PolkaLibraryFactsWords.line(facts.starters[piece.id]) {
                        Text(verbatim: line).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.text2).lineLimit(1)
                    }
                    if chosen {
                        Text(text["polkaLibrary.starter.begin"])
                            .polkaText(PolkaType.label)
                            .foregroundStyle(PolkaColor.paper)
                            .padding(.horizontal, PolkaSpace.lg)
                            .frame(minHeight: PolkaSize.control)
                            .background(PolkaColor.ink, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
                    } else {
                        PolkaIcon(.right, size: PolkaMeasure.iconMedium).foregroundStyle(PolkaColor.ink)
                    }
                }
            }
        }
        .buttonStyle(PolkaPressStyle(surface: .paper, cornerRadius: PolkaRadius.lg))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text.format("polkaLibrary.starter.spoken", piece.title.of(text.language), piece.composer.of(text.language)))
        .accessibilityHint(text["polkaLibrary.starters.line"])
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default) { open(piece) }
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
