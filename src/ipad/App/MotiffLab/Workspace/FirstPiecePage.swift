import SwiftUI

/// «Откройте первую пьесу» (spec library-on-call §4, Andrei 2026-12-01): while there is no piece, the library shows the
/// ways a piece comes in, the same cards as Add piece (`AddPieceRoutes`), and the example piece, in place of an empty list;
/// the pieces saved online that are not here stay below as cards, and the account stays in the header's corner. Once a
/// piece is here the list takes its place. A starter library, when there is one, takes the example's place.
struct FirstPiecePage: View {
    let text: UIText
    /// The projects saved online that are not on this iPad.
    let online: [OnlineProject]
    let picked: (Result<URL, Error>) -> Void
    let demo: () -> Void
    let folder: (Result<URL, Error>) -> Void
    let getHere: (OnlineProject) -> Void
    /// A recording picked is being made a piece.
    @State private var adding = false

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-8")) {
            VStack(alignment: .leading, spacing: CGFloat.ds("s-4")) {
                VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
                    Text(text["library.firstTitle"])
                        .dsType(.title)
                        .foregroundStyle(Color.ds("ink"))
                        .accessibilityAddTraits(.isHeader)
                    Text(text["library.firstWhat"])
                        .dsType(.body)
                        .foregroundStyle(Color.ds("ink-2"))
                        .fixedSize(horizontal: false, vertical: true)
                }
                AddPieceRoutes(text: text, picked: picked, demo: demo, folder: folder, adding: $adding)
            }
            .frame(maxWidth: 560, alignment: .leading)
            if !online.isEmpty {
                OnlineShelf(text: text, projects: online, get: getHere)
            }
        }
    }
}
