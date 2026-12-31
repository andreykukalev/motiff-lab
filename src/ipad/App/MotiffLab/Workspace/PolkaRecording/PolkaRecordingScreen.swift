import SwiftUI

/// The piece screen of the kit «Полка» for a recording (version 2.0, stage 2; brief 4.13.10; canvas B-145 to B-147,
/// B-118, B-10): a piece that is only its recording, or one recording of a piece with notes, shown over the notes'
/// screen (PolkaPieceScreen, `materials`). Laid out by the piece screen's one frame (PolkaPieceFrame), which the notes'
/// screen shares: the top bar, the recording's wave (PolkaRecordingWaveView), the shelf to listen, slow down and loop a
/// segment (PolkaRecordingShelf), and one panel at a time, «Отрезки записи» from the shelf's «Отрезки» (B-148) or
/// «Звук записи» from its «Звук» (B-147), and over the shelf the recording's whole strip (PolkaRecordingStrip, R-01). A message on that strip says what the library tells
/// of the piece, a press on Play the iPad's audio could not take, a segment taken off or an entry removed, with the
/// way back, and a mark put, with the offer of a name; the name's dialog stands over the whole screen. All its state
/// is its session's (PolkaRecordingSession) and the player's, but the open panel, which is the
/// screen's.
struct PolkaRecordingScreen: View {
    @StateObject private var session: PolkaRecordingSession
    let details: PolkaPieceDetails?
    /// The piece's sources: those of the screen it stands over, or its own for a piece that is only its recording.
    @StateObject private var materials: PolkaPieceMaterials
    /// The piece is only its recording, so its sound goes on under the library; over the notes' or the PDF's screen, which
    /// gives its `materials`, it stops as that screen goes out of sight.
    private let isWholePiece: Bool
    let back: () -> Void
    /// A panel of the recording's screen: one at a time (kit rules, «Области»).
    enum Panel {
        case segments, sound, materials
    }

    /// The panel open, kept through a turn of the iPad.
    @State private var panel: Panel?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.isEnabled) private var enabled

    init(piece: OpenPiece, original: String? = nil, details: PolkaPieceDetails? = nil, materials: PolkaPieceMaterials? = nil,
         back: @escaping () -> Void) {
        _session = StateObject(wrappedValue: PolkaRecordingSession(piece: piece, original: original))
        _materials = StateObject(wrappedValue: materials ?? PolkaPieceMaterials(piece: piece))
        isWholePiece = materials == nil
        self.details = details
        self.back = back
    }

    /// A panel is remembered for its recording: a piece may have several.
    private func remembered(_ panel: Panel) -> AnyHashable { [session.original, panel] as [AnyHashable] }

    var body: some View {
        PolkaPieceFrame(panelOpen: panel != nil, leave: { panel = nil }, hasStrip: true) { _ in
            PolkaRecordingHeader(session: session, details: details, materials: materials, back: back)
        } content: { _, _ in
            PolkaRecordingWaveView(session: session)
        } panel: { layout in
            switch panel {
            case .segments:
                PolkaRecordingSegmentsPanelHost(session: session, layout: layout, close: { panel = nil }).polkaPanelLeft(remembered(.segments))
            case .sound:
                PolkaRecordingSoundPanelHost(session: session, layout: layout, close: { panel = nil }).polkaPanelLeft(remembered(.sound))
            case .materials:
                PolkaMaterialsPanel(materials: materials, layout: layout, close: { panel = nil }).polkaPanelLeft(remembered(.materials))
            case nil:
                EmptyView()
            }
        } strip: {
            PolkaRecordingStrip(session: session).overlay(alignment: .bottom) { PolkaRecordingTells(session: session, strip: session.strip) }
        } shelf: {
            PolkaRecordingShelf(session: session, panel: panel, toggle: toggle)
        } over: {
            if let naming = session.naming { PolkaRecordingNaming(session: session, naming: naming) }
        }
        .environment(\.polkaOpensMaterials) { toggle(.materials) }
        .modifier(PolkaSoundsUnderLibrary(source: isWholePiece ? PolkaRecordingUnderLibrary(session) : nil))
        .onChange(of: enabled) { _, seen in if !isWholePiece { PolkaRecordingUnderLibrary(session).stands(seen ? .shown : .aside) } }
        .task { await session.appeared() }
        .onDisappear { session.disappeared() }
        .onChange(of: scenePhase) { _, phase in if phase != .active { session.leftActive() } }
        .onChange(of: details?.told) { _, told in if let told { session.show(told) } }
        // While a panel is open the strip stays thin (kit «Весь холст в виде «Лист на пюпитре»»).
        .onChange(of: panel != nil, initial: true) { _, open in session.strip.panel(open: open) }
    }

    /// «Отрезки» or «Звук» on the shelf, «Материалы пьесы» of the top bar: its panel opens (its first frame is marked for the
    /// speed tests) in place of another, or closes.
    private func toggle(_ pressed: Panel) {
        if panel != pressed { PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame) }
        panel = panel == pressed ? nil : pressed
    }
}

/// What the session tells, on the recording's strip as on the piece's line, or over the open one, with what it offers (the way back of a
/// segment taken off or an entry removed, a name for a mark just put).
private struct PolkaRecordingTells: View {
    @ObservedObject var session: PolkaRecordingSession
    @ObservedObject var strip: PolkaStripModel

    var body: some View {
        if let shown = session.notice {
            PolkaOnLine(clears: !strip.isOpen && PolkaNotice.shownFor != nil) {
                PolkaPieceTold(notice: shown, text: session.text, bringBack: session.bringBack, offer: session.offer)
            }
            .padding(.bottom, strip.isOpen ? PolkaSize.strip : 0)
        }
    }
}

/// The top bar of a recording's screen (canvas ZV-01, B-75; B-118 for a piece that is only its recording): «Библиотека»,
/// «Запись | Ноты» or «Запись | Распознать» with the way to the piece's other sources (PolkaSourcePair), and «Ещё» at the end
/// with «Сведения о пьесе» and «Материалы пьесы», what of «Ещё» is a recording's too. The title is the one of the piece's line in the
/// library (`details`), so what the details write shows at once.
struct PolkaRecordingHeader: View {
    @ObservedObject var session: PolkaRecordingSession
    let details: PolkaPieceDetails?
    @ObservedObject var materials: PolkaPieceMaterials
    let back: () -> Void

    var body: some View {
        let text = session.text
        PolkaPieceTopBar(title: details?.title ?? session.piece.title, composer: details?.composer,
                         pair: materials.paired ? PolkaSourcePair(materials: materials) : nil,
                         way: .library(PolkaAction(title: text["polkaPiece.library"], perform: back))) {
            PolkaReadOnlySign(piece: session.piece, text: text)
            // The places of «Закладки», the eye and the pencil on the notes.
            PolkaBookmarksPlace(text: text)
            PolkaBarPlace()
            PolkaReadOnlySign(piece: session.piece, text: text, inPencilPlace: true)
            PolkaMoreButton(name: text["polkaPiece.more"]) { close in
                PolkaRecordingMore(text: text, details: details?.open, close: close)
            }
        }
    }
}

/// What «Ещё» opens on a recording: the piece's details and «Материалы пьесы».
private struct PolkaRecordingMore: View {
    let text: UIText
    let details: (() -> Void)?
    let close: () -> Void
    @Environment(\.polkaPopoverWidth) private var room

    var body: some View {
        VStack(spacing: PolkaSpace.sm) {
            if let details { PolkaMoreItem(title: text["polkaLibrary.details"], sign: .icon(.info), close: close, action: details) }
            PolkaMaterialsRow(text: text, close: close)
        }
        .frame(width: min(PolkaSize.panelWidth, room ?? .infinity))
    }
}
