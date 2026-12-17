import SwiftUI

/// The piece screen of the kit «Полка» for a piece that is only its recording (version 2.0, stage 2; brief 4.13.10;
/// canvas B-145, B-118, B-10), laid out by the piece screen's one frame (PolkaPieceFrame), which the notes' screen
/// shares: the top bar, the recording's wave in rows (PolkaRecordingWaveView) and the shelf to listen, slow down and
/// loop a segment (PolkaRecordingShelf). It has no strip and no panel in this part; a notice over the shelf says what
/// the library tells of the piece and a press on Play the iPad's audio could not take. All its state is its session's
/// (PolkaRecordingSession) and the player's.
struct PolkaRecordingScreen: View {
    @StateObject private var session: PolkaRecordingSession
    let details: PolkaPieceDetails?
    let back: () -> Void

    init(piece: OpenPiece, details: PolkaPieceDetails? = nil, back: @escaping () -> Void) {
        _session = StateObject(wrappedValue: PolkaRecordingSession(piece: piece))
        self.details = details
        self.back = back
    }

    var body: some View {
        PolkaPieceFrame(notice: session.notice.map { PolkaPieceFrameNotice(text: $0.text, id: $0.id) }) { _ in
            PolkaRecordingHeader(session: session, details: details, back: back)
        } content: { _, _ in
            PolkaRecordingWaveView(session: session)
        } panel: { _ in
            EmptyView()
        } strip: {
            EmptyView()
        } shelf: { wide in
            PolkaRecordingShelf(session: session, landscape: wide)
        } over: {
            EmptyView()
        }
        .task { await session.appeared() }
        .onDisappear { session.disappeared() }
        .onChange(of: details?.told) { _, told in if let told { session.show(told) } }
    }
}

/// The top bar of a recording's screen (canvas B-145, B-10; B-118 for a piece that is only its recording): «Библиотека»
/// back, «Запись» before the title, the recording's length beside it once it is known, and «Ещё» at the end with
/// «Сведения о пьесе», the one thing of «Ещё» that is a recording's too. The pencil, «Получить ноты из записи» and the
/// materials come with their parts. The title is the one of the piece's line in the library (`details`), so what the
/// details write shows at once.
struct PolkaRecordingHeader: View {
    @ObservedObject var session: PolkaRecordingSession
    let details: PolkaPieceDetails?
    let back: () -> Void
    @State private var more = false

    var body: some View {
        let text = session.text
        let length = session.player.length
        PolkaPieceTopBar(title: details?.title ?? session.piece.title, subtitle: length > 0 ? SourceLayers.duration(length) : nil,
                         badge: text["polkaRecording.badge"], back: PolkaAction(title: text["polkaPiece.library"], perform: back)) {
            if let open = details?.open {
                Button {
                    PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
                    more = true
                } label: {
                    PolkaIcon(.more, size: PolkaMeasure.iconLarge).frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                }
                .buttonStyle(PolkaPressStyle(surface: .paper))
                .accessibilityLabel(text["polkaPiece.more"])
                .polkaPopover(isPresented: $more) {
                    PolkaMoreItem(title: text["polkaLibrary.details"], close: { more = false }, action: open)
                        .frame(width: PolkaSize.panelWidth)
                }
            }
        }
    }
}
