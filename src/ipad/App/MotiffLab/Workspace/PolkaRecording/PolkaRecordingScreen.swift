import SwiftUI

/// The piece screen of the kit «Полка» for a recording (version 2.0, stage 2; brief 4.13.10; canvas B-145 to B-147,
/// B-118, B-10): a piece that is only its recording, or one recording of a piece with notes, shown over the notes'
/// screen (PolkaPieceScreen, `materials`). Laid out by the piece screen's one frame (PolkaPieceFrame), which the notes'
/// screen shares: the top bar, the recording's wave (PolkaRecordingWaveView), the shelf to listen, slow down and loop a
/// segment (PolkaRecordingShelf), and «Звук записи» as its panel, opened by the shelf's «Звук» (B-147). It has no
/// strip; a notice over the wave's foot says what the library tells of the piece, a press on Play the iPad's audio
/// could not take, and a segment taken off, with the way back. All its state is its session's
/// (PolkaRecordingSession) and the player's, but the open panel and its height, which are the screen's.
struct PolkaRecordingScreen: View {
    @StateObject private var session: PolkaRecordingSession
    let details: PolkaPieceDetails?
    /// The piece's notes and recordings, when the piece has notes too; nil for a piece that is only its recording.
    let materials: PolkaPieceMaterials?
    let back: () -> Void
    /// «Звук записи» open, and its height in portrait as chosen, kept through a turn of the iPad.
    @State private var soundOpen = false
    @State private var panelHeight = PolkaPanelHeight.normal
    @Environment(\.scenePhase) private var scenePhase

    init(piece: OpenPiece, original: String? = nil, details: PolkaPieceDetails? = nil, materials: PolkaPieceMaterials? = nil,
         back: @escaping () -> Void) {
        _session = StateObject(wrappedValue: PolkaRecordingSession(piece: piece, original: original))
        self.details = details
        self.materials = materials
        self.back = back
    }

    var body: some View {
        PolkaPieceFrame(panelOpen: soundOpen, panelHeight: panelHeight, line: PolkaRecordingWave.leastHeight) { _ in
            PolkaRecordingHeader(session: session, details: details, materials: materials, back: back)
        } content: { _, _ in
            PolkaRecordingWaveView(session: session) { told }
        } panel: { layout in
            if soundOpen {
                PolkaRecordingSoundPanelHost(session: session, layout: layout, close: { soundOpen = false }, resize: { panelHeight = $0 })
            }
        } strip: {
            EmptyView()
        } shelf: { wide in
            PolkaRecordingShelf(session: session, landscape: wide, soundOpen: soundOpen, toggleSound: toggleSound)
        } over: {
            EmptyView()
        }
        .task { await session.appeared() }
        .onDisappear { session.disappeared() }
        .onChange(of: scenePhase) { _, phase in if phase == .background { session.wentToBackground() } }
        .onChange(of: details?.told) { _, told in if let told { session.show(told) } }
    }

    /// «Звук» on the shelf: «Звук записи» opens (its first frame is marked for the speed tests), or closes.
    private func toggleSound() {
        if !soundOpen { PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame) }
        soundOpen.toggle()
    }

    /// The notice over the wave's foot, as the notes' stands over the foot of the notes: what the session tells, a
    /// segment taken off with the way back.
    @ViewBuilder private var told: some View {
        if let shown = session.notice {
            PolkaPieceTold(notice: shown, text: session.text, bringBack: session.bringBack)
        }
    }
}

/// The top bar of a recording's screen (canvas B-145, B-10; B-118 for a piece that is only its recording): the way
/// back, «Библиотека», or «К нотам» in a piece with notes (B-10), «Запись» before the title, the recording's length
/// beside it once it is known, the materials button in a piece with notes (PolkaMaterialsButton), and «Ещё» at the end
/// with «Сведения о пьесе», the one thing of «Ещё» that is a recording's too. The pencil and «Получить ноты из
/// записи» come with their parts. The title is the one of the piece's line in the library (`details`), so what the
/// details write shows at once.
struct PolkaRecordingHeader: View {
    @ObservedObject var session: PolkaRecordingSession
    let details: PolkaPieceDetails?
    let materials: PolkaPieceMaterials?
    let back: () -> Void

    var body: some View {
        let text = session.text
        let length = session.player.length
        PolkaPieceTopBar(title: details?.title ?? session.piece.title, subtitle: length > 0 ? SourceLayers.duration(length) : nil,
                         badge: text["polkaRecording.badge"],
                         back: PolkaAction(title: text[materials == nil ? "polkaPiece.library" : "polkaPiece.materials.toNotes"], perform: back)) {
            if let materials { PolkaMaterialsButton(materials: materials) }
            if let open = details?.open {
                PolkaMoreButton(name: text["polkaPiece.more"]) { close in
                    PolkaMoreItem(title: text["polkaLibrary.details"], close: close, action: open)
                        .frame(width: PolkaSize.panelWidth)
                }
            }
        }
    }
}
