import SwiftUI

/// The first-launch page (spec library-on-call §4; v1.12 plan item 5, the lead's decision 1): while there is no piece, the
/// library shows Für Elise first and largest, the way to start, whose three hints then show what to do on it
/// (`FirstHints`); under it «Начать с классики», the other pieces the app carries (v1.17, `StarterShelf`); then the ways
/// a piece comes in, each a card with its name, a plain line and, quieter, what it takes
/// (`AddRoute`), two to a row where they fit. A card only chooses its way, which the library presents (`addingPieces`).
/// The pieces saved online that are not here stay below as cards, and the account stays in the header's corner. Once a
/// piece is here the list takes its place.
struct FirstPiecePage: View {
    let text: UIText
    /// The projects saved online that are not on this iPad.
    let online: [OnlineProject]
    let demo: () -> Void
    /// A piece of «Начать с классики» tapped.
    let starter: (StarterPiece) -> Void
    let choose: (AddPieceWay) -> Void
    let getHere: (OnlineProject) -> Void

    /// The page's width at most: the example's card and two cards of the ways side by side, on a 11-inch iPad in either
    /// orientation (the UI assessment of 2026-12-05: the cards took a third of the screen, the rest empty). The two widths
    /// are layout measures, not design values: `tokens.css` has no token for a column's measure, so they stay here as the
    /// page's 560 before them and the Reference card's 320 do.
    private static let width: CGFloat = 880
    /// A card of the ways at its narrowest: two to a row from an iPad mini's portrait up, one with less room; three never
    /// fit in `width`.
    private static let cardWidth: CGFloat = 300

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-8")) {
            VStack(alignment: .leading, spacing: CGFloat.ds("s-4")) {
                heading(text["library.firstTitle"])
                demoCard
            }
            // No piece is here yet, so none is marked; Für Elise is the card above.
            StarterShelf(text: text, pieces: StarterPieces.others, large: true, added: { _ in false }, open: starter)
                .frame(maxWidth: Self.width, alignment: .leading)
            VStack(alignment: .leading, spacing: CGFloat.ds("s-4")) {
                VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
                    heading(text["library.firstOwn"])
                    Text(text["library.firstWhat"])
                        .dsType(.body)
                        .foregroundStyle(Color.ds("ink-2"))
                        .fixedSize(horizontal: false, vertical: true)
                }
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: Self.cardWidth), spacing: CGFloat.ds("s-4"), alignment: .top)],
                    alignment: .leading, spacing: CGFloat.ds("s-4")
                ) {
                    ForEach(AddPieceWay.allCases) { way in
                        Button {
                            choose(way)
                        } label: {
                            AddRoute(way: way, text: text)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("ml-first-\(way.rawValue)")
                    }
                }
            }
            .frame(maxWidth: Self.width, alignment: .leading)
            if !online.isEmpty {
                OnlineShelf(text: text, projects: online, get: getHere)
            }
        }
    }

    private func heading(_ words: String) -> some View {
        Text(words)
            .dsType(.title)
            .foregroundStyle(Color.ds("ink"))
            .accessibilityAddTraits(.isHeader)
    }

    /// «Начать с «К Элизе»»: the example piece as the page's largest card, in the accent's tint, pointing the way in.
    private var demoCard: some View {
        Button(action: demo) {
            HStack(alignment: .center, spacing: CGFloat.ds("s-5")) {
                Icon(name: "playf", size: CGFloat.ds("icon-l"))
                    .foregroundStyle(Color.ds("on-accent"))
                    .frame(width: CGFloat.ds("h-touch"), height: CGFloat.ds("h-touch"))
                    .background(Color.ds("accent"), in: Circle())
                VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
                    Text(text["library.demoTitle"])
                        .dsType(.heading)
                        .foregroundStyle(Color.ds("ink"))
                    Text(text["library.demoLine"])
                        .dsType(.body)
                        .foregroundStyle(Color.ds("ink-2"))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(CGFloat.ds("s-6"))
            .frame(maxWidth: Self.width, alignment: .leading)
            .background(Color.ds("accent-tint"), in: RoundedRectangle(cornerRadius: CGFloat.ds("r-l")))
            .overlay(RoundedRectangle(cornerRadius: CGFloat.ds("r-l")).strokeBorder(Color.ds("accent")))
            .contentShape(RoundedRectangle(cornerRadius: CGFloat.ds("r-l")))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("ml-first-demo")
    }
}
