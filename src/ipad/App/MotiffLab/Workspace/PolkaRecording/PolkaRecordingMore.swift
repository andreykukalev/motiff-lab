import SwiftUI

/// «•••» of a recording (canvas ZV-31): «Звук записи», «Подсказки», the piece's details, «Материалы пьесы» and, where the bar has no
/// room for «Закладки», their list; in a third of the screen the piece's sources stand first in it (PolkaMoreButton). «Записать себя» begins a take
/// of the segment at once, and «Запись и вы» is there once there is one. «Карандаш» joins them as its part is built. Lit while «Звук записи» makes the recording sound other than it is, and while a hint is open, which the screen
/// says nowhere else.
struct PolkaRecordingMore: View {
    let session: PolkaRecordingSession
    let details: (() -> Void)?
    let toggle: (PolkaRecordingScreen.Panel) -> Void
    @ObservedObject private var shaping: RecordingShaping
    @ObservedObject private var hints: RecordingHints
    /// Read here: what the popover shows is not inside the bar.
    @Environment(\.polkaBarHoldsBookmarks) private var barHoldsBookmarks

    init(session: PolkaRecordingSession, details: (() -> Void)?, toggle: @escaping (PolkaRecordingScreen.Panel) -> Void) {
        self.session = session
        self.details = details
        self.toggle = toggle
        shaping = session.player.shaping
        hints = session.hints
    }

    var body: some View {
        let text = session.text
        PolkaMoreButton(name: text["polkaPiece.more"], lit: shaping.semitones != 0 || shaping.cents != 0 || shaping.bassUp || hints.open != nil) { close in
            PolkaRecordingMoreRows(session: session, details: details, listsBookmarks: !barHoldsBookmarks, toggle: toggle, close: close)
        }
    }
}

private struct PolkaRecordingMoreRows: View {
    @ObservedObject var session: PolkaRecordingSession
    let details: (() -> Void)?
    let listsBookmarks: Bool
    let toggle: (PolkaRecordingScreen.Panel) -> Void
    let close: () -> Void
    @Environment(\.polkaPopoverWidth) private var room

    var body: some View {
        let text = session.text
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            if listsBookmarks {
                PolkaMoreItem(title: text["polkaPiece.bookmarks"], sign: .icon(.bookmark), close: close) { toggle(.bookmarks) }
            }
            PolkaMoreItem(title: text["polkaRecording.sound"], sign: .icon(.wave), close: close) { toggle(.sound) }
                .polkaUnavailable(session.soundWaits)
                .accessibilityIdentifier("ml-recording-sound")
            PolkaMoreItem(title: text["polkaRecording.hints"], sign: .icon(.keyboard), close: close) { toggle(.hints) }
                .polkaUnavailable(session.soundWaits)
                .accessibilityIdentifier("ml-recording-hints")
            PolkaMoreItem(title: text["polkaRecording.turns.record"], sign: .icon(.mic), close: close, action: session.turns.record)
                .polkaUnavailable(session.turns.recordWaits)
                .accessibilityIdentifier("ml-recording-record")
            if !session.turns.takes.list.all.isEmpty {
                PolkaMoreItem(title: text["polkaRecording.turns"], sign: .icon(.wave), close: close) { toggle(.turns) }
                    .accessibilityIdentifier("ml-recording-turns")
            }
            if let details { PolkaMoreItem(title: text["polkaLibrary.details"], sign: .icon(.info), close: close, action: details) }
            PolkaMaterialsRow(text: text, close: close)
        }
        .frame(width: min(PolkaSize.panelWidth, room ?? .infinity))
    }
}
