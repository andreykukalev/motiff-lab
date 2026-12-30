import SwiftUI

/// Where a recording goes, as its dialogs show it (canvas B-149, B-151, B-152, «Куда»): the pieces that can take one
/// and the choice, the musician's or, until they choose, the one suggested (`PolkaIntake.suggested`). On the main actor,
/// as the library it reads.
@MainActor
struct PolkaIntakeWhere {
    let pieces: [LibraryEntry]
    let target: PolkaIntake.Target
    private let suggested: PolkaIntake.Target

    init(library: LibraryModel, chosen: PolkaIntake.Target?) {
        let pieces = PolkaIntake.pieces(of: library)
        self.pieces = pieces
        suggested = PolkaIntake.suggested(among: pieces, open: library.piece?.file, recent: library.recentItems.map(\.entry.url))
        // A piece chosen that has left the library meanwhile is no choice any more.
        if case .piece(let file) = chosen, !pieces.contains(where: { $0.url == file }) {
            target = suggested
        } else {
            target = chosen ?? suggested
        }
    }

    /// The piece chosen; nil for a new piece.
    var piece: LibraryEntry? {
        entry(of: target)
    }

    /// The piece «К пьесе в библиотеке» takes when it is chosen: the one chosen before, else the one suggested, else
    /// the library's first; nil when no piece can take a recording.
    var offered: LibraryEntry? {
        piece ?? entry(of: suggested) ?? pieces.first
    }

    private func entry(of target: PolkaIntake.Target) -> LibraryEntry? {
        guard case .piece(let file) = target else { return nil }
        return pieces.first { $0.url == file }
    }
}

/// «Куда» as two choices (canvas B-149, B-151): «К пьесе в библиотеке», with the piece in its card under its words
/// while it is chosen, a touch of which opens the pieces to choose from, and «Новой пьесой». With no piece that can take a recording
/// the first cannot be chosen and says why.
struct PolkaIntakeTargetRows: View {
    let place: PolkaIntakeWhere
    let text: UIText
    /// The line under «Новой пьесой»; the canvas gives the test build's dialog a shorter one.
    var newPieceLine: String?
    let choose: (PolkaIntake.Target) -> Void
    let pick: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            Text(text["polkaIntake.where"]).polkaText(PolkaType.overline).foregroundStyle(PolkaColor.textMuted)
                .accessibilityAddTraits(.isHeader)
            let offered = place.offered
            // The piece chosen stands in the row's card, under its words (B-149; S16 of the 1.22 screen check).
            VStack(alignment: .leading, spacing: 0) {
                PolkaChoiceRow(title: text["polkaIntake.toPiece"], detail: text["polkaIntake.toPiece.line"], chosen: place.piece != nil,
                               action: { if let offered { choose(.piece(offered.url)) } }, framed: false)
                    .polkaUnavailable(offered == nil ? text["polkaIntake.toPiece.none"] : nil)
                    .accessibilityIdentifier("ml-intake-to-piece")
                if let piece = place.piece {
                    PolkaIntakePieceField(title: piece.title, detail: piece.composer, text: text, action: pick)
                        .padding(.leading, PolkaChoiceRow.wordsInset)
                        .padding([.trailing, .bottom], PolkaSpace.md)
                }
            }
            .polkaChoiceCard(chosen: place.piece != nil)
            if offered == nil {
                PolkaMissingLine(words: text["polkaIntake.toPiece.none"]).accessibilityHidden(true)
            }
            PolkaChoiceRow(title: text["polkaIntake.newPiece"], detail: newPieceLine ?? text["polkaIntake.newPiece.line"],
                           chosen: place.piece == nil) {
                choose(.newPiece)
            }
            .accessibilityIdentifier("ml-intake-new-piece")
        }
    }
}

/// The piece a recording goes to, as a field that opens the pieces to choose from (canvas B-149, B-152: the title in
/// the list's face, the composer beside it, an arrow down), which looks as the fields whose value is chosen from a list.
struct PolkaIntakePieceField: View {
    let title: String
    let detail: String?
    let text: UIText
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: PolkaSpace.md) {
                // Side by side, or the composer under the title: a value is never cut.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: PolkaSpace.md) {
                        name
                        Spacer(minLength: 0)
                        composer
                    }
                    VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                        name
                        composer
                    }
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                PolkaIcon(.down, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.ink)
            }
            .padding(.horizontal, PolkaFormMeasure.inset)
            .padding(.vertical, PolkaSpace.xs)
            .polkaFieldFace()
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
        .accessibilityLabel(text.format("polkaIntake.piece.spoken", title))
        .accessibilityHint(text["polkaIntake.piece.choose"])
        .accessibilityInputLabels([title])
        .accessibilityIdentifier("ml-intake-piece")
    }

    private var name: some View {
        Text(title).polkaText(PolkaType.titleItem).foregroundStyle(PolkaColor.ink)
    }

    @ViewBuilder private var composer: some View {
        if let detail { Text(detail).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted) }
    }
}

/// The pieces to choose from, in a dialog's place while one is being chosen: the library's search over them (its own
/// rules, `LibraryShelf.apply`, and its order, `LibrarySearch.ranked`), then each piece by its title and composer, the chosen one marked; with `offersNew`
/// «Новой пьесой» stands first (B-152, where «Куда» is one field). A touch chooses and brings the dialog back.
struct PolkaIntakePieceList: View {
    let place: PolkaIntakeWhere
    let text: UIText
    var offersNew = false
    let choose: (PolkaIntake.Target) -> Void
    @State private var search = ""

    var body: some View {
        let found = LibrarySearch.ranked(LibraryShelf.apply(place.pieces, LibraryQuery(search: search), locale: Locale(identifier: text.language)),
                                         LibraryShelf.words(search))
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            PolkaSearchField(search: $search, text: text) {
                if !LibraryShelf.words(search).isEmpty, let first = found.first { choose(.piece(first.url)) }
            }
            if offersNew && search.isEmpty {
                PolkaChoiceRow(title: text["polkaIntake.newPiece"], detail: text["polkaIntake.newPiece.line"], chosen: place.piece == nil) {
                    choose(.newPiece)
                }
            }
            if found.isEmpty {
                Text(text[place.pieces.isEmpty ? "polkaIntake.toPiece.none" : "polkaIntake.piece.none"])
                    .polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted)
                    .frame(minHeight: PolkaSize.control)
            }
            LazyVStack(alignment: .leading, spacing: PolkaSpace.xs) {
                ForEach(found) { entry in
                    PolkaChoiceRow(title: entry.title, detail: entry.composer, chosen: place.piece?.url == entry.url) {
                        choose(.piece(entry.url))
                    }
                }
            }
        }
    }
}

/// The file or video a dialog is about, on the window's plate (canvas B-149, B-151, B-152): the wave's icon, its
/// name and one line about it.
struct PolkaIntakeCard: View {
    let name: String
    let detail: String

    var body: some View {
        HStack(spacing: PolkaSpace.md) {
            PolkaIcon(.wave, size: PolkaMeasure.iconLarge).foregroundStyle(PolkaColor.ink)
            PolkaTitleAndDetail(title: name, detail: detail)
            Spacer(minLength: 0)
        }
        .polkaPlate()
        .accessibilityElement(children: .combine)
    }
}
