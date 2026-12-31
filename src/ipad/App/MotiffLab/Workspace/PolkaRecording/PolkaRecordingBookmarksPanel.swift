import SwiftUI

/// «Закладки» of a recording (canvas ZV-34; kit rules, «Запись: участок и закладки»), opened by «Закладки» of the top bar: its bookmarks in
/// the order of the recording, each by its number and its name in the musician's hand over the time it starts at (PolkaContentsRow, the
/// notes' list too). A touch chooses the bookmark; the list stays, and no sound starts by it. «•••» renames it at its place in the wave or
/// deletes it, told with «Вернуть». With none it says how one is made; a list that could not be read says so.
struct PolkaRecordingBookmarksPanel: View {
    @ObservedObject var session: PolkaRecordingSession
    let layout: PolkaPiecePanelLayout
    let close: () -> Void
    /// From a window back to the wave, where the name is typed.
    @Environment(\.polkaPanelLeave) private var leave

    private var bookmarks: PolkaRecordingBookmarks { session.bookmarks }
    private var text: UIText { session.text }

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.bookmarks"], icon: .bookmark, flush: true, text: text, close: close) {
            LazyVStack(alignment: .leading, spacing: 0) {
                if let unread = bookmarks.keepsNothing {
                    if session.sound != .loading { line(unread).accessibilityIdentifier("ml-bookmarks-unread") }
                } else if bookmarks.entries.isEmpty {
                    line(text["polkaRecording.bookmarks.none"]).accessibilityIdentifier("ml-bookmarks-none")
                }
                ForEach(bookmarks.entries) { row($0) }
            }
        }
    }

    private func line(_ words: String) -> some View {
        Text(words).polkaText(PolkaType.body).foregroundStyle(PolkaColor.text2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(PolkaSpace.lg)
            .background(PolkaColor.paper)
    }

    private func row(_ entry: RecordingWorkAnswer.Segment) -> some View {
        PolkaContentsRow(number: String(bookmarks.number(of: entry)), name: entry.name ?? "", detail: session.exact(entry.startMs),
                         spoken: bookmarks.touchWords(of: entry), chosen: bookmarks.current?.id == entry.id,
                         menu: PolkaContentsRow.Menu(text: text, rename: { rename(entry) }, delete: { bookmarks.remove(entry) })) {
            bookmarks.choose(entry)
        }
        .polkaUnavailable(session.soundWaits)
        .accessibilityIdentifier("ml-bookmarks-row")
    }

    private func rename(_ entry: RecordingWorkAnswer.Segment) {
        bookmarks.rename(entry)
        leave?()
    }
}
