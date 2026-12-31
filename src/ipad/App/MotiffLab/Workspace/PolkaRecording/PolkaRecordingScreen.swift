import SwiftUI

/// The piece screen of the kit «Полка» for a recording (kit rules, «Запись: подбор на слух»; canvas ZV-01, ZV-04, ZV-05): a piece that is
/// only its recording, or one recording of a piece with notes, shown over the notes' screen (PolkaPieceScreen, `materials`). Laid out by the
/// piece screen's one frame (PolkaPieceFrame), which the notes' screen shares: the top bar, the recording's wave (PolkaRecordingWaveView), under it with «Клавиши» the keyboard (PolkaRecordingKeyboard),
/// the whole recording's map (PolkaRecordingMap) and the bar to listen, slow down and loop a segment (PolkaRecordingShelf); one panel at a
/// time, its bookmarks from «Закладки» (ZV-34) «Звук записи» or «Подсказки» from «•••» (ZV-17, ZV-18). A message on the map's line says what the
/// library tells of the piece, a press on Play the iPad's audio could not take, a segment taken off or an entry removed, with the way
/// back; a bookmark's name is typed at its place over the wave. All its state is its session's (PolkaRecordingSession) and the player's, but the
/// open panel, which is the screen's.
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
        case bookmarks, sound, materials, hints, turns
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
        PolkaPieceFrame(panelOpen: panel != nil, leave: { panel = nil }, hasStrip: true, away: session.turns.recording) { _ in
            PolkaRecordingHeader(session: session, details: details, materials: materials, panel: panel, toggle: toggle, back: back)
        } content: { _, _ in
            VStack(spacing: 0) {
                PolkaRecordingWaveView(session: session)
                PolkaRecordingKeyboard(session: session)
            }
            // While the musician records themselves the wave stays where it is and takes no touch; it is no page, so its theme stays.
            .allowsHitTesting(!session.turns.recording)
            .accessibilityHidden(session.turns.recording)
            .preference(key: PolkaThemedEnds.self, value: [.top, .bottom])
        } panel: { layout in
            switch panel {
            case .bookmarks:
                PolkaRecordingBookmarksPanel(session: session, layout: layout, close: { panel = nil }).polkaPanelLeft(remembered(.bookmarks))
            case .sound:
                PolkaRecordingSoundPanelHost(session: session, layout: layout, close: { panel = nil }).polkaPanelLeft(remembered(.sound))
            case .materials:
                PolkaMaterialsPanel(materials: materials, layout: layout, close: { panel = nil }).polkaPanelLeft(remembered(.materials))
            case .hints:
                PolkaRecordingHintsPanelHost(session: session, layout: layout, close: { panel = nil }).polkaPanelLeft(remembered(.hints))
            case .turns:
                PolkaRecordingTurnsPanel(session: session, layout: layout, close: { panel = nil }).polkaPanelLeft(remembered(.turns))
            case nil:
                EmptyView()
            }
        } strip: {
            PolkaRecordingMap(session: session).overlay(alignment: .bottom) { PolkaRecordingTells(session: session, told: session.told) }
        } shelf: {
            PolkaRecordingShelf(session: session)
        } over: {
            if session.turns.recording { PolkaRecordingCapsule(turns: session.turns, text: session.text) }
            if let entry = session.bookmarks.naming { PolkaRecordingNameField(session: session, entry: entry).id(entry.id) }
        }
        .environment(\.polkaOpensMaterials) { toggle(.materials) }
        .background { PolkaRecordingKeys(session: session, takes: enabled && session.bookmarks.naming == nil && !session.turns.recording) }
        .modifier(PolkaSoundsUnderLibrary(source: isWholePiece ? PolkaRecordingUnderLibrary(session) : nil))
        .modifier(PolkaRecordingHintsFollowing(session: session))
        .onChange(of: enabled) { _, seen in if !isWholePiece { PolkaRecordingUnderLibrary(session).stands(seen ? .shown : .aside) } }
        .task { await session.appeared() }
        .onDisappear { session.disappeared() }
        .onReceive(session.turns.opens) { panel = .turns }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { session.backActive() } else { session.leftActive() }
            // Not as iPadOS asks for the microphone, which only takes the app's activity for a moment.
            if phase == .background { session.turns.leave() }
        }
        .onChange(of: details?.told) { _, told in if let told { session.show(told) } }
    }

    /// «Закладки» in the top bar, or «Звук записи» or «Подсказки» in «•••»: its panel opens (its first frame is marked for the speed tests) in place of
    /// the other, or closes.
    private func toggle(_ pressed: Panel) {
        if panel != pressed { PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame) }
        panel = panel == pressed ? nil : pressed
    }
}

/// What the session tells, on the map's line as on the notes', with the way back of a segment taken off or an entry removed.
private struct PolkaRecordingTells: View {
    let session: PolkaRecordingSession
    @ObservedObject var told: PolkaTold

    /// «Вернуть» of the musician's own take deleted.
    private var putTakeBack: PolkaAction {
        PolkaAction(title: PolkaSessionNotice.Offer.putTakeBack.title(session.text)) {
            told.close()
            session.turns.takes.putBack()
        }
    }

    var body: some View {
        if let shown = told.notice {
            PolkaOnLine(clears: PolkaNotice.shownFor != nil) {
                PolkaPieceTold(notice: shown, text: session.text, bringBack: session.bringBack, offer: shown.offer == .putTakeBack ? putTakeBack : nil)
            }
        }
    }
}

/// The top bar of a recording's screen (canvas ZV-01, B-75): «Библиотека», «Запись | Ноты» or «Запись | Распознать» with the way to the
/// piece's other sources (PolkaSourcePair), the title over the recording's length and the composer, «Закладки» with their list,
/// and «•••». The title is the one of the piece's line in the library (`details`), so what the details write shows at once.
struct PolkaRecordingHeader: View {
    @ObservedObject var session: PolkaRecordingSession
    let details: PolkaPieceDetails?
    @ObservedObject var materials: PolkaPieceMaterials
    let panel: PolkaRecordingScreen.Panel?
    let toggle: (PolkaRecordingScreen.Panel) -> Void
    let back: () -> Void

    var body: some View {
        let text = session.text
        PolkaPieceTopBar(title: details?.title ?? session.piece.title, composer: Self.line(length: session.player.length, composer: details?.composer),
                         pair: materials.paired ? PolkaSourcePair(materials: materials) : nil,
                         way: .library(PolkaAction(title: text["polkaPiece.library"], perform: back))) {
            PolkaReadOnlySign(piece: session.piece, text: text)
            PolkaBookmarksButton(text: text, open: panel == .bookmarks) { toggle(.bookmarks) }
            PolkaReadOnlySign(piece: session.piece, text: text, inPencilPlace: true)
            PolkaRecordingMore(session: session, details: details?.open, toggle: toggle)
        }
    }

    /// «2:54 · Бетховен»; what is not known is left out.
    static func line(length: Int, composer: String?) -> String {
        [length > 0 ? SourceLayers.duration(length) : nil, composer].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }
}
