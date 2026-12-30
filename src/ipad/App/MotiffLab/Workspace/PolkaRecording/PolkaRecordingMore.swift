import SwiftUI

/// «•••» of a recording (canvas ZV-31): «Звук записи», with several sources «Материалы пьесы», which shows them in place of the rows,
/// the piece's details and, where the bar has no room for «Закладки», its list. «Подсказки», «Записать себя» and «Карандаш» join them as
/// their parts are built. Lit while «Звук записи» makes the recording sound other than it is, which the screen says nowhere else.
struct PolkaRecordingMore: View {
    let session: PolkaRecordingSession
    let materials: PolkaPieceMaterials
    let details: (() -> Void)?
    let toggle: (PolkaRecordingScreen.Panel) -> Void
    @ObservedObject private var shaping: RecordingShaping

    init(session: PolkaRecordingSession, materials: PolkaPieceMaterials, details: (() -> Void)?, toggle: @escaping (PolkaRecordingScreen.Panel) -> Void) {
        self.session = session
        self.materials = materials
        self.details = details
        self.toggle = toggle
        shaping = session.player.shaping
    }

    var body: some View {
        let text = session.text
        PolkaMoreButton(name: text["polkaPiece.more"], lit: shaping.semitones != 0 || shaping.cents != 0 || shaping.bassUp) { close in
            PolkaRecordingMoreRows(session: session, materials: materials, details: details, toggle: toggle, close: close)
        }
    }
}

private struct PolkaRecordingMoreRows: View {
    @ObservedObject var session: PolkaRecordingSession
    @ObservedObject var materials: PolkaPieceMaterials
    let details: (() -> Void)?
    let toggle: (PolkaRecordingScreen.Panel) -> Void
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
                PolkaMoreItem(title: text["polkaPiece.bookmarks"], sign: .icon(.bookmark), close: close) { toggle(.segments) }
            }
            PolkaMoreItem(title: text["polkaRecording.sound"], sign: .icon(.wave), close: close) { toggle(.sound) }
                .polkaUnavailable(session.soundWaits)
                .accessibilityIdentifier("ml-recording-sound")
            if materials.sources.count > 1 {
                PolkaMoreItem(title: text["polkaPiece.more.materials"], sign: .icon(.layers), close: {}, action: { sources = true })
                    .accessibilityIdentifier("ml-more-materials")
            }
            if let details { PolkaMoreItem(title: text["polkaLibrary.details"], sign: .icon(.info), close: close, action: details) }
        }
        .frame(width: PolkaSize.panelWidth)
    }
}
