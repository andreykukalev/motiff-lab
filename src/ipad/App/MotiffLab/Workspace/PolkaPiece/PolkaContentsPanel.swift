import SwiftUI

/// The list of the bookmarks at the right (canvas NT-05, NT-06, B-25, B-144; behavior.ru.md, «Закладки у нот»; #1440): «Закладки» of the
/// top bar, and as «Оглавление» of «Ещё» (`whole`) the same list with the phrases, the notes on the margins and the pages under it.
/// Bookmarks go from the piece's start, a number only at a phrase; a touch of a row takes its place in work, and the list stays.
/// «•••» of a bookmark renames it or takes it out, told with «Вернуть» (PolkaPieceBookmarks). With no bookmarks it says how one is put.
struct PolkaContentsPanel: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject private var kept: ContentsController
    @ObservedObject private var selection: SelectionModel
    let whole: Bool
    let layout: PolkaPiecePanelLayout
    /// «Переименовать»: the screen asks the name.
    let ask: (PolkaPieceDialog) -> Void
    let close: () -> Void

    init(session: PolkaPieceSession, whole: Bool, layout: PolkaPiecePanelLayout, ask: @escaping (PolkaPieceDialog) -> Void,
         close: @escaping () -> Void) {
        self.session = session
        kept = session.phrases.bookmarks.kept
        selection = session.score.selectionModel
        self.whole = whole
        self.layout = layout
        self.ask = ask
        self.close = close
    }

    private var text: UIText { session.text }

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: text[whole ? "polkaPiece.contents" : "polkaPiece.bookmarks"], icon: whole ? .list : .bookmark,
                            flush: true, text: text, close: close) {
            LazyVStack(alignment: .leading, spacing: 0) {
                if whole { PolkaContentsHeading(title: text["polkaPiece.bookmarks"]) }
                bookmarks
                if whole {
                    phrases
                    PolkaContentsMargins(session: session, marks: session.score.marksModel)
                    PolkaContentsPages(session: session, score: session.score)
                }
            }
        }
    }

    @ViewBuilder private var bookmarks: some View {
        let entries = session.phrases.bookmarks.entries
        if entries.isEmpty {
            Text(text["polkaPiece.bookmarks.none"]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.text2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(PolkaSpace.lg)
                .background(PolkaColor.paper)
                .accessibilityIdentifier("ml-bookmarks-none")
        }
        ForEach(entries) { entry in
            PolkaContentsRow(number: entry.number, name: entry.name, detail: entry.address.text, spoken: entry.spoken(text), chosen: isChosen(entry.bookmark.ticks),
                             menu: PolkaContentsRow.Menu(text: text, rename: { ask(session.phrases.bookmarks.renaming(entry)) },
                                                         delete: { session.phrases.bookmarks.remove(entry) })) {
                session.phrases.bookmarks.choose(entry.bookmark.ticks)
            }
            .accessibilityIdentifier("ml-bookmarks-row")
        }
    }

    @ViewBuilder private var phrases: some View {
        let rows = PolkaPhraseMap.rows(selection.phrases)
        if !rows.isEmpty { PolkaContentsHeading(title: text["polkaPiece.phrases"]) }
        ForEach(rows, id: \.number) { place in
            PolkaContentsRow(number: place.number, name: place.name, detail: place.address(in: session.player.barBeats).text,
                             spoken: place.spoken(in: session.player.barBeats, text), chosen: isChosen(place.span)) {
                session.phrases.bookmarks.choose(place.span)
            }
            .accessibilityIdentifier("ml-contents-phrase")
        }
    }

    private func isChosen(_ ticks: Range<Double>) -> Bool {
        selection.selection.map { $0.onset..<$0.end } == ticks
    }
}

/// «Заметки» of «Оглавление» (B-25): the notes on the margins by their numbers; a touch shows one in the notes, the place stays.
private struct PolkaContentsMargins: View {
    let session: PolkaPieceSession
    @ObservedObject var marks: MarksModel
    /// From a window back to the notes a note is shown in.
    @Environment(\.polkaPanelLeave) private var leave

    var body: some View {
        let notes = marks.marks.notes
        if !notes.isEmpty { PolkaContentsHeading(title: session.text["polkaPiece.contents.notes"]) }
        ForEach(notes) { note in
            let address = session.player.barBeats.address(of: note.onset..<max(note.end, note.onset), bars: note.firstBar...max(note.lastBar, note.firstBar))
            PolkaContentsRow(number: String(marks.marks.number(of: note)), name: note.text, detail: address.text,
                             spoken: [note.text, note.addressSpoken].joined(separator: ", ")) {
                Task { await session.score.reveal(note.onset) }
                leave?()
            }
        }
    }
}

/// «Страницы» of «Оглавление» (B-25): a touch brings the page; the place and the cursor stay.
private struct PolkaContentsPages: View {
    let session: PolkaPieceSession
    @ObservedObject var score: ScoreController
    /// From a window back to the page brought.
    @Environment(\.polkaPanelLeave) private var leave

    var body: some View {
        let pages = score.pages
        if pages.count > 0 {
            PolkaContentsHeading(title: session.text["polkaPiece.contents.pages"])
            ForEach(1...pages.count, id: \.self) { page in
                let now = page >= pages.first && page <= pages.last
                PolkaContentsRow(detail: session.text.format(now ? "polkaPiece.contents.page.now" : "polkaPiece.contents.page", String(page))) {
                    session.turn(toPage: page)
                    leave?()
                }
                .accessibilityIdentifier("ml-contents-page")
            }
        }
    }
}

/// A section's name in «Оглавление», where the rows go from side to side.
private struct PolkaContentsHeading: View {
    let title: String

    var body: some View {
        PolkaPanelHeading(title: title)
            .padding(.horizontal, PolkaSpace.lg)
            .padding(.vertical, PolkaSpace.md)
    }
}

/// A row of the list (NT-05): the number and the name in the musician's hand, the bars under the name or, with no name, alone;
/// the chosen one on `band` with an `edge` stripe at its start; «•••» at its end where there is what to do with it.
private struct PolkaContentsRow: View {
    struct Menu {
        let text: UIText
        let rename: () -> Void
        let delete: () -> Void
    }

    var number: String?
    var name = ""
    let detail: String
    /// What VoiceOver says of it; nil: the words as shown.
    var spoken: String?
    var chosen = false
    var menu: Menu?
    let touch: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Button(action: touch) { face }
                .buttonStyle(PolkaPressStyle(cornerRadius: 0))
                .accessibilityLabel(spoken ?? detail)
                .polkaSelected(chosen)
                .accessibilityActions {
                    if let menu {
                        Button(menu.text["polkaPiece.bookmark.rename"], action: menu.rename)
                        Button(menu.text["polkaPiece.bookmark.delete"], action: menu.delete)
                    }
                }
            if let menu {
                PolkaRowMenu(name: menu.text["polkaPiece.bookmark.more"], of: spoken ?? detail, iconSize: PolkaBarMeasure.icon,
                             target: PolkaBookmarkMeasure.more) { close in
                    PolkaMoreItem(title: menu.text["polkaPiece.bookmark.rename"], sign: .icon(.pencil), close: close, action: menu.rename)
                    PolkaRule(colour: PolkaColor.hair)
                    PolkaMoreItem(title: menu.text["polkaPiece.bookmark.delete"], sign: .icon(.trash), close: close, action: menu.delete)
                }
                .padding(.trailing, PolkaSpace.xs)
            }
        }
        .background(chosen ? PolkaColor.band : Color.clear)
        .background(PolkaColor.paper)
        .overlay(alignment: .leading) {
            if chosen { Rectangle().fill(PolkaColor.edge).frame(width: PolkaBookmarkMeasure.stripe).allowsHitTesting(false) }
        }
        .overlay(alignment: .bottom) { PolkaRule(colour: PolkaColor.hair) }
    }

    private var face: some View {
        HStack(spacing: PolkaSpace.sm) {
            Text(number ?? "").polkaText(PolkaType.handPlace).foregroundStyle(PolkaColor.pencil).lineLimit(1).fixedSize()
                .frame(minWidth: PolkaMeasure.phraseRowNumber, alignment: .leading)
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                if !name.isEmpty { Text(name).polkaText(PolkaType.handPlace).foregroundStyle(PolkaColor.pencil).lineLimit(2) }
                Text(detail)
                    .polkaText(name.isEmpty ? PolkaType.label.sized(PolkaBookmarkMeasure.barsAlone) : PolkaType.caption.sized(PolkaBookmarkMeasure.bars))
                    .foregroundStyle(name.isEmpty ? PolkaColor.ink : PolkaColor.textMuted).monospacedDigit()
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .padding(.leading, PolkaSpace.lg)
        .padding(.vertical, PolkaSpace.sm)
        .frame(maxWidth: .infinity, minHeight: PolkaBookmarkMeasure.row, alignment: .leading)
        .contentShape(Rectangle())
    }
}
