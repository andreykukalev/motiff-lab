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
        case bookmarks, sound, materials, hints, turns, recognise
    }

    /// The panel open, kept through a turn of the iPad.
    @State private var panel: Panel?
    /// «Распознать»: the bars read of a stretch stand in place of the wave.
    @StateObject private var recognition = PolkaRecordingRecognition()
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
            PolkaRecordingHeader(session: session, details: details, materials: materials, panel: panel, toggle: toggle, recognise: recogniseStretch, ask: askEither, back: back)
        } content: { _, _ in
            VStack(spacing: 0) {
                wave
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
            case .recognise:
                PolkaRecordingRecognisePanel(session: session, recognition: recognition, layout: layout, stretch: recogniseStretch, close: { panel = nil })
                    .polkaPanelLeft(remembered(.recognise))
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
            PolkaRecordingRecognitionWindows(session: session, recognition: recognition, materials: materials)
        }
        .environment(\.polkaRecordingWays, ways)
        .environment(\.polkaOpensMaterials) { toggle(.materials) }
        .background { PolkaRecordingKeys(session: session, takes: enabled && session.bookmarks.naming == nil && recognition.window == nil && !session.turns.recording) }
        .modifier(PolkaSoundsUnderLibrary(source: isWholePiece ? PolkaRecordingUnderLibrary(session) : nil))
        .modifier(PolkaRecordingHintsFollowing(session: session))
        .onChange(of: enabled) { _, seen in if !isWholePiece { PolkaRecordingUnderLibrary(session).stands(seen ? .shown : .aside) } }
        .task {
            recognition.take(session, materials)
            await session.appeared()
        }
        .onDisappear {
            recognition.leave()
            session.disappeared()
        }
        // The bars read came: they take the panel's room too.
        .onChange(of: recognition.shown == nil) { _, none in if !none, panel == .recognise { panel = nil } }
        .onReceive(session.turns.opens) { panel = .turns }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { session.backActive() } else { session.leftActive() }
            // Not as iPadOS asks for the microphone, which only takes the app's activity for a moment.
            if phase == .background { session.turns.leave() }
        }
        .onChange(of: details?.told) { _, told in if let told { session.show(told) } }
    }

    /// The wave, or over it, where it stays as it stands, the bars read of a stretch.
    private var wave: some View {
        PolkaRecordingWaveView(session: session)
            .accessibilityHidden(recognition.shown != nil)
            .overlay {
                if let shown = recognition.shown {
                    PolkaRecordingReadBars(session: session, recognition: recognition, shown: shown) { ask(aboutStretch: true) }
                }
            }
    }

    /// «Участок» and «Вся запись» under «Распознать».
    private var ways: (_ close: @escaping () -> Void) -> AnyView {
        { close in
            AnyView(PolkaRecordingWays(session: session, recognition: recognition) {
                close()
                recogniseStretch()
            } whole: {
                close()
                recognition.window = .whole
            }
            .frame(width: PolkaRecordMeasure.readWayWidth))
        }
    }

    /// The segment read before shows as it was; any other, and one whose bars show already, is asked about in the panel.
    private func recogniseStretch() {
        guard recognition.shown == nil, let kept = recognition.kept else { return ask(aboutStretch: true) }
        Task {
            await recognition.open(kept)
            if recognition.shown == nil { ask(aboutStretch: true) }
        }
    }

    private func askEither() {
        if panel != .recognise { recognition.asksStretch = false }
        toggle(.recognise)
    }

    private func ask(aboutStretch: Bool) {
        // The whole stretch is asked about, not the bar that goes round in it, and its new bars come in place of the wave.
        if aboutStretch, recognition.shown != nil { recognition.close() }
        recognition.asksStretch = aboutStretch
        if panel != .recognise { toggle(.recognise) }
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
    /// «Распознать участок».
    let recognise: () -> Void
    /// «Распознать» of a narrow window, whose panel has the two ways.
    let ask: () -> Void
    let back: () -> Void

    var body: some View {
        let text = session.text
        PolkaPieceTopBar(title: details?.title ?? session.piece.title, composer: Self.line(length: session.player.length, composer: details?.composer),
                         pair: materials.paired ? PolkaSourcePair(materials: materials, asking: panel == .recognise, ask: ask) : nil,
                         way: .library(PolkaAction(title: text["polkaPiece.library"], perform: back))) {
            PolkaReadOnlySign(piece: session.piece, text: text)
            PolkaBookmarksButton(text: text, open: panel == .bookmarks) { toggle(.bookmarks) }
            PolkaReadOnlySign(piece: session.piece, text: text, inPencilPlace: true)
            PolkaRecordingMore(session: session, materials: materials, details: details?.open, toggle: toggle, recognise: recognise)
        }
    }

    /// «2:54 · Бетховен»; what is not known is left out.
    static func line(length: Int, composer: String?) -> String {
        [length > 0 ? SourceLayers.duration(length) : nil, composer].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }
}
