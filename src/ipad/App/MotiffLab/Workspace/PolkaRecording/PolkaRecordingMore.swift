import SwiftUI

/// «•••» of a recording (canvas ZV-31): «Звук записи», «Подсказки», with several sources «Материалы пьесы», which shows them in place of the rows,
/// the piece's details and, where the bar has no room for «Закладки», its list. «Записать себя» begins a take of the segment
/// at once, and «Запись и вы» is there once there is one; «Распознать участок» where «Распознать» in the top bar has given way to «Ноты». «Карандаш» joins them as its part is built. Lit while «Звук записи» makes the recording sound other than it is, and while a hint is open, which the screen
/// says nowhere else.
struct PolkaRecordingMore: View {
    let session: PolkaRecordingSession
    let materials: PolkaPieceMaterials
    let details: (() -> Void)?
    let toggle: (PolkaRecordingScreen.Panel) -> Void
    let recognise: () -> Void
    @ObservedObject private var shaping: RecordingShaping
    @ObservedObject private var hints: RecordingHints

    init(session: PolkaRecordingSession, materials: PolkaPieceMaterials, details: (() -> Void)?, toggle: @escaping (PolkaRecordingScreen.Panel) -> Void,
         recognise: @escaping () -> Void) {
        self.session = session
        self.materials = materials
        self.details = details
        self.toggle = toggle
        self.recognise = recognise
        shaping = session.player.shaping
        hints = session.hints
    }

    var body: some View {
        let text = session.text
        PolkaMoreButton(name: text["polkaPiece.more"], lit: shaping.semitones != 0 || shaping.cents != 0 || shaping.bassUp || hints.open != nil) { close in
            PolkaRecordingMoreRows(session: session, materials: materials, details: details, toggle: toggle, recognise: recognise, close: close)
        }
    }
}

private struct PolkaRecordingMoreRows: View {
    @ObservedObject var session: PolkaRecordingSession
    @ObservedObject var materials: PolkaPieceMaterials
    let details: (() -> Void)?
    let toggle: (PolkaRecordingScreen.Panel) -> Void
    let recognise: () -> Void
    let close: () -> Void
    /// «Материалы пьесы» was touched: the sources show in place of the rows until «•••» is closed.
    @State private var sources = false
    @Environment(\.polkaTopBarWidth) private var width

    var body: some View {
        if sources { PolkaSourceList(materials: materials, close: close) } else { rows }
    }

    private var rows: some View {
        let text = session.text
        return VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            if width < PolkaBarMeasure.composerLeast {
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
            if session.wholeSegment != nil, let open = materials.open, [.main, .others].contains(materials.notes(of: open)) {
                PolkaMoreItem(title: text["polkaRecording.read.stretch.title"], sign: .icon(.note), close: close, action: recognise)
                    .polkaUnavailable(session.soundWaits)
                    .accessibilityIdentifier("ml-recording-recognise")
            }
            if materials.sources.count > 1 {
                PolkaMoreItem(title: text["polkaPiece.more.materials"], sign: .icon(.layers), close: {}, action: { sources = true })
                    .accessibilityIdentifier("ml-more-materials")
            }
            if let details { PolkaMoreItem(title: text["polkaLibrary.details"], sign: .icon(.info), close: close, action: details) }
        }
        .frame(width: PolkaSize.panelWidth)
    }
}
