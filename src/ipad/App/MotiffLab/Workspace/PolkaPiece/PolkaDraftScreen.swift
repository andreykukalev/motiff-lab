import SwiftUI

/// The sheet of a draft over the piece (canvas B-11, B-29, DR-21…DR-23; brief 4.10): a window from the screen's top edge that its bar pulls
/// down, in the piece screen's one frame (PolkaPieceFrame): what draft it is and of what, its rows of notes
/// (PolkaDraftSheet), the shelf, and its panels: the metronome's, «Изменить пробу» (PolkaTryChangePanel), «Сопровождение» (PolkaAccompanimentPanel) and the assistant's, here about the draft's place. While the notes of a try are changed by
/// hand, that one row over the falling lanes (PolkaTryNotesLanes). A touch of the paper puts all but the notes away. It
/// only places; the rows, the sound and the panels are the draft's (PolkaDraft).
struct PolkaDraftScreen: View {
    let drafts: PolkaDrafts
    @ObservedObject var draft: PolkaDraft
    let session: PolkaPieceSession
    /// The piece's title.
    let piece: String
    let assistant: PolkaAssistantLinks?
    let text: UIText
    /// Opens «Черновики пьесы» once the sheet is closed.
    let list: () -> Void
    @State private var panel: Panel?
    /// Changes the notes of the row chosen by hand, in the rows' place (B-31).
    @State private var byHand: PolkaTryNotes?
    /// The conversation with the assistant whose name is asked.
    @State private var naming: AssistantChat?
    /// How much larger than usual the words are read.
    @ScaledMetric(relativeTo: .body) private var scale: Double = 1

    /// The one panel that is open.
    enum Panel {
        case metronome
        /// «Изменить пробу», and its «Ритм пробы».
        case change, rhythm
        /// These two show on the sheet what is not in the draft yet.
        case accompaniment, assistant

        var changesTry: Bool { self == .change || self == .rhythm }
    }

    var body: some View {
        GeometryReader { proxy in
            let safe = proxy.safeAreaInsets
            PolkaPanelsReader(panels: draft.panels, content: screen)
                .polkaWholeWindow(top: safe.top, screen: safe.top + proxy.size.height + safe.bottom)
        }
        .accessibilityAction(.escape, byHand == nil ? close : endByHand)
        // What a panel offered goes with it.
        .onChange(of: panel) { was, now in
            if was == .assistant { PolkaPieceAssistant(session).clearShown() }
            // A pattern tapped in «Новая проба» is shown as its panel opens.
            if was != now, now != .accompaniment { drafts.offers.clear() }
        }
        .overlay {
            if let naming { PolkaPieceDialogView(dialog: .conversation(naming), session: session) { self.naming = nil } }
        }
    }

    private func close() { drafts.close() }

    private func beginByHand() {
        PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
        panel = nil
        // The try alone is heard and led, and no way back takes it away meanwhile.
        if draft.choice.comparing { draft.toggleComparison() }
        draft.beside.pause()
        drafts.tries.keepRemoved()
        byHand = PolkaTryNotes(draft: draft, tries: drafts.tries, text: text)
    }

    private func endByHand() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        byHand?.end()
        byHand = nil
    }

    private func screen(away: Bool) -> some View {
        PolkaPieceFrame(panelOpen: panel != nil, leave: { panel = nil }, away: away, grows: true, bringBack: draft.panels.bringBack) { _ in
            Group {
                if let byHand {
                    PolkaTryNotesBar(notes: byHand, draft: draft, piece: piece, text: text, back: endByHand)
                } else {
                    PolkaDraftBar(drafts: drafts, draft: draft, piece: piece, text: text, panel: $panel, list: list, close: close)
                }
            }
            .polkaAway(away, slides: true)
        } content: { _, _ in
            VStack(spacing: 0) {
                sheet.frame(maxHeight: byHand == nil ? .infinity : PolkaLaneMeasure.editSheet)
                if let byHand { PolkaTryNotesLanes(notes: byHand, panels: draft.panels, text: text) }
            }
            .overlay(alignment: .bottom) { PolkaDraftTells(drafts: drafts, told: drafts.told, session: session, text: text).environment(\.polkaMessageOverNotes, away) }
        } panel: { layout in
            switch panel {
            case .metronome:
                PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.metronome"], icon: .metro, row: PolkaMetronomeWith(text: text),
                                    text: text, close: { panel = nil }) {
                    PolkaMetronomePanel(text: text)
                } footer: {
                }
            case .change, .rhythm: PolkaTryChangePanel(layout: layout, tries: drafts.tries, draft: draft, text: text, panel: $panel, byHand: beginByHand)
            case .accompaniment: PolkaAccompanimentPanel(layout: layout, offers: drafts.offers, draft: draft, text: text, close: { panel = nil })
            case .assistant:
                PolkaAssistantPanel(session: session, layout: layout, open: { assistant?.open($0) }, details: nil, correct: nil, rename: { naming = $0 }, close: { panel = nil })
            case nil: EmptyView()
            }
        } strip: {
        } shelf: {
            PolkaDraftShelf(draft: draft, text: text, panel: $panel, endByHand: byHand == nil ? nil : endByHand)
        } over: {
        }
    }

    /// The rows of notes, or the one whose notes are changed by hand.
    private var sheet: some View {
        ZStack {
            PolkaColor.page
            PolkaSheetView(webView: draft.sheet.view.webView)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { draft.looks(text: scale, width: $0) }
                .onChange(of: scale) { draft.looks(text: scale) }
                .overlay(alignment: .topLeading) { PolkaTryMenu(tries: drafts.tries, draft: draft, text: text) }
                .overlay(alignment: .topLeading) { PolkaTryChord(offers: drafts.offers, text: text) }
            if let problem = draft.problem { PolkaMissingLine(words: problem).padding(PolkaSpace.xl).polkaOnPage() }
        }
    }
}

/// The sheet's top bar (DR-21, B-32): «Черновик», its name, the piece and the bars it is of, «Новая проба», «⋯» and the ×.
private struct PolkaDraftBar: View {
    let drafts: PolkaDrafts
    @ObservedObject var draft: PolkaDraft
    let piece: String
    let text: UIText
    @Binding var panel: PolkaDraftScreen.Panel?
    let list: () -> Void
    let close: () -> Void
    @State private var newOpen = false

    var body: some View {
        PolkaWindowBar(height: PolkaSize.topbar, close: PolkaAction(title: text["polkaDraft.close"], perform: close)) {
            HStack(spacing: PolkaSpace.sm) {
                ViewThatFits(in: .horizontal) {
                    row(whole: true, named: true)
                    row(whole: false, named: true)
                    row(whole: false, named: false)
                }
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                PolkaMoreButton(name: text["polkaDraft.more"]) { more($0) }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-draft-bar")
    }

    /// The words in the middle of the bar and «Новая проба» at its end, `named` or its sign alone where there is no room.
    private func row(whole: Bool, named: Bool) -> some View {
        let new = PolkaNewTryLabel(text: text, named: named)
        return HStack(spacing: PolkaSpace.sm) {
            // As wide as the buttons and the × at the other end.
            Color.clear.frame(width: 2 * PolkaSize.control, height: 0)
            Button {} label: { new }.buttonStyle(.polka(.normal, place: .panel)).hidden().accessibilityHidden(true)
            words(whole: whole)
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityAddTraits(.isHeader)
                .accessibilityLabel(spoken)
            Button {
                PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
                newOpen = true
            } label: { new }
                .buttonStyle(PolkaOpeningStyle(open: newOpen || panel == .accompaniment))
                .accessibilityLabel(text["polkaDraft.new"])
                .accessibilityIdentifier("ml-draft-new")
                .polkaPopover(isPresented: $newOpen) {
                    PolkaNewTryList(tries: drafts.tries, offers: drafts.offers, draft: draft, text: text, accompany: {
                        PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
                        panel = .accompaniment
                    }, close: { newOpen = false })
                }
        }
    }

    private func words(whole: Bool) -> some View {
        HStack(spacing: PolkaSpace.md) {
            if whole {
                Text(text["polkaDraft.plate"]).polkaText(PolkaType.shelfLabel)
                    .padding(.horizontal, PolkaSpace.md)
                    .padding(.vertical, PolkaSpace.xs)
                    .background(PolkaColor.track, in: Capsule())
                    .fixedSize()
            }
            Text(draft.name).polkaText(PolkaType.titlePage).fixedSize(horizontal: whole, vertical: false)
            if whole { Text(from).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).fixedSize() }
        }
        .lineLimit(1)
    }

    /// «К Элизе · 9–23», without the bars where they are the draft's name.
    private var from: String {
        [piece, draft.bars.map(\.text).flatMap { $0 == draft.name ? nil : $0 }].compactMap { $0 }.joined(separator: " · ")
    }

    private var spoken: String {
        let bars = draft.bars.map { $0.words(text) }
        return [text["polkaDraft.plate"], draft.name == draft.bars?.text ? nil : draft.name, piece, bars].compactMap { $0 }.joined(separator: ", ")
    }

    private func more(_ closeMenu: @escaping () -> Void) -> some View {
        PolkaMenuItems {
            PolkaMenuItem(title: text["polkaDraft.list.all"], sign: .list, close: closeMenu) {
                close()
                list()
            }
            if let listed = drafts.openDraft {
                PolkaDraftMoreItems(text: text, close: closeMenu, rename: { drafts.naming = listed }, delete: { drafts.remove(listed) })
            }
        }
        .frame(width: PolkaMeasure.menuWidth - 2 * PolkaSpace.sm)
    }
}

/// What the sheet tells, on a line over its shelf, or with the panels away on a band of the page at its foot: that the draft was made, with «Отменить»; that a try sounds in the piece, with «Открыть в нотах»; and what else has a way back here.
private struct PolkaDraftTells: View {
    let drafts: PolkaDrafts
    @ObservedObject var told: PolkaTold
    let session: PolkaPieceSession
    let text: UIText
    @Environment(\.polkaMessageOverNotes) private var overNotes

    var body: some View {
        if let shown = told.notice {
            let words = PolkaPieceTold(notice: shown, text: text, bringBack: drafts.undoMade, offer: shown.offer.flatMap(wayBack))
            if overNotes { words } else { PolkaOnLine { words } }
        }
    }

    private func wayBack(_ offer: PolkaSessionNotice.Offer) -> PolkaAction? {
        let perform: (() -> Void)? = switch offer {
        case .putTryBack, .undoTry: drafts.tries.putBack
        case .takeOfferOut: drafts.tries.takeOfferOut
        case .openInNotes: { drafts.close(at: drafts.open?.from?.inPiece) }
        case .putConversationBack: { PolkaPieceAssistant(session).putConversationBack() }
        default: nil
        }
        return perform.map { PolkaAction(title: offer.title(text), perform: $0) }
    }
}

/// Over the piece's screen: the sheet of the draft that is open and the name asked for a draft; and what of the screen opens the list of drafts.
struct PolkaDraftOver: ViewModifier {
    let session: PolkaPieceSession
    @ObservedObject private var drafts: PolkaDrafts
    /// The piece's title as the library has it.
    let title: String?
    let assistant: PolkaAssistantLinks?
    let materials: PolkaPieceMaterials
    @Binding var panel: PolkaPieceScreen.Panel?

    init(session: PolkaPieceSession, title: String?, assistant: PolkaAssistantLinks?, materials: PolkaPieceMaterials, panel: Binding<PolkaPieceScreen.Panel?>) {
        self.session = session
        self.assistant = assistant
        self.materials = materials
        drafts = session.tools.drafts
        self.title = title
        _panel = panel
    }

    private var text: UIText { session.text }

    func body(content: Content) -> some View {
        ZStack {
            content
                .environment(\.polkaOpensDrafts, list)
                .allowsHitTesting(drafts.open == nil)
                .accessibilityHidden(drafts.open != nil)
            if let open = drafts.open {
                PolkaDraftScreen(drafts: drafts, draft: open, session: session, piece: title ?? session.piece.title, assistant: assistant, text: text, list: list).id(open.id)
            }
            if let named = drafts.naming {
                PolkaNameDialog(title: text["polkaDraft.rename"], field: text["polkaDraft.name"], action: text["polkaDraft.rename.save"], text: text, initial: named.name,
                                save: { name in Task { await drafts.rename(named, to: name) } }, close: { drafts.naming = nil })
            }
            PolkaTryNaming(tries: drafts.tries, text: text)
        }
        .onAppear { drafts.opensRecording = { [weak materials] in materials?.show(recording: $0) } }
    }

    private func list() {
        PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
        PolkaPencil(session).take(nil)
        panel = .drafts
    }
}
