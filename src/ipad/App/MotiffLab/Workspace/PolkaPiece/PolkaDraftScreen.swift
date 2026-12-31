import SwiftUI

/// The sheet of a draft over the piece (canvas B-11, B-29, DR-21…DR-23; brief 4.10): a window from the screen's top edge that its bar pulls
/// down, in the piece screen's one frame (PolkaPieceFrame): what draft it is and of what, its rows of notes
/// (PolkaDraftSheet), the shelf, and its panels: the metronome's and «Изменить пробу» (PolkaTryChangePanel); while the notes of a try are changed by
/// hand, that one row over the falling lanes (PolkaTryNotesLanes). A touch of the paper puts all but the notes away. It
/// only places; the rows, the sound and the panels are the draft's (PolkaDraft).
struct PolkaDraftScreen: View {
    let drafts: PolkaDrafts
    @ObservedObject var draft: PolkaDraft
    /// The piece's title.
    let piece: String
    let text: UIText
    /// Opens «Черновики пьесы» once the sheet is closed.
    let list: () -> Void
    @State private var panel: Panel?
    /// Changes the notes of the row chosen by hand, in the rows' place (B-31).
    @State private var byHand: PolkaTryNotes?
    /// How much larger than usual the words are read.
    @ScaledMetric(relativeTo: .body) private var scale: Double = 1

    /// The one panel that is open.
    enum Panel {
        case metronome
        /// «Изменить пробу», and its «Ритм пробы».
        case change, rhythm

        var changesTry: Bool { self != .metronome }
    }

    var body: some View {
        GeometryReader { proxy in
            let safe = proxy.safeAreaInsets
            PolkaPanelsReader(panels: draft.panels, content: screen)
                .polkaWholeWindow(true, seen: true, top: safe.top, screen: safe.top + proxy.size.height + safe.bottom) { EmptyView() }
        }
        .accessibilityAction(.escape, byHand == nil ? close : endByHand)
    }

    private func close() { drafts.close() }

    private func beginByHand() {
        PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
        panel = nil
        byHand = PolkaTryNotes(draft: draft, tries: drafts.tries, text: text)
    }

    private func endByHand() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        byHand?.end()
        byHand = nil
    }

    private func screen(away: Bool) -> some View {
        PolkaPieceFrame(panelOpen: panel != nil, leave: { panel = nil }, away: away, bringBack: draft.panels.bringBack) { _ in
            Group {
                if let byHand {
                    PolkaTryNotesBar(notes: byHand, draft: draft, piece: piece, text: text, back: endByHand)
                } else {
                    PolkaDraftBar(drafts: drafts, draft: draft, piece: piece, text: text, list: list, close: close)
                }
            }
            .polkaAway(away, slides: true)
        } content: { _, _ in
            VStack(spacing: 0) {
                sheet.frame(maxHeight: byHand == nil ? .infinity : PolkaLaneMeasure.editSheet)
                if let byHand { PolkaTryNotesLanes(notes: byHand, panels: draft.panels, text: text) }
            }
            .overlay(alignment: .bottom) { PolkaDraftTells(drafts: drafts, told: drafts.told, text: text) }
        } panel: { layout in
            switch panel {
            case .metronome:
                PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.metronome"], icon: .metro, row: PolkaMetronomeWith(text: text),
                                    text: text, close: { panel = nil }) {
                    PolkaMetronomePanel(text: text)
                } footer: {
                }
            case .change, .rhythm: PolkaTryChangePanel(layout: layout, tries: drafts.tries, draft: draft, text: text, panel: $panel, byHand: beginByHand)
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
            PolkaDraftSheetView(sheet: draft.sheet)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { draft.looks(text: scale, width: $0) }
                .onChange(of: scale) { draft.looks(text: scale) }
                .overlay(alignment: .topLeading) { PolkaTryMenu(tries: drafts.tries, draft: draft, text: text) }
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
                .buttonStyle(.polka(newOpen ? .main : .normal, place: .panel))
                .accessibilityLabel(text["polkaDraft.new"])
                .accessibilityIdentifier("ml-draft-new")
                .polkaPopover(isPresented: $newOpen) { PolkaNewTryList(tries: drafts.tries, draft: draft, text: text) { newOpen = false } }
        }
    }

    private func words(whole: Bool) -> some View {
        HStack(spacing: PolkaSpace.md) {
            if whole {
                Text(text["polkaDraft.plate"]).polkaText(PolkaType.shelfLabel)
                    .padding(.horizontal, PolkaSpace.md)
                    .padding(.vertical, PolkaSpace.xs)
                    .background(PolkaColor.surface3, in: Capsule())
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
        VStack(spacing: PolkaSpace.sm) {
            PolkaMoreItem(title: text["polkaDraft.list.all"], sign: .icon(.list), close: closeMenu) {
                close()
                list()
            }
            if let listed = drafts.openDraft {
                PolkaDraftMoreItems(text: text, close: closeMenu, rename: { drafts.naming = listed }, delete: { drafts.remove(listed) })
            }
        }
        .frame(width: PolkaSize.panelWidth)
    }
}

/// What the sheet tells, on a line over its shelf: that the draft was made, with «Отменить».
private struct PolkaDraftTells: View {
    let drafts: PolkaDrafts
    @ObservedObject var told: PolkaTold
    let text: UIText

    var body: some View {
        if let shown = told.notice {
            PolkaOnLine { PolkaPieceTold(notice: shown, text: text, bringBack: drafts.undoMade,
                                          offer: shown.offer == .putTryBack ? PolkaAction(title: PolkaSessionNotice.Offer.putTryBack.title(text), perform: drafts.tries.putBack) : nil) }
        }
    }
}

/// Over the piece's screen: the sheet of the draft that is open and the name asked for a draft; and what of the screen opens the list of drafts.
struct PolkaDraftOver: ViewModifier {
    let session: PolkaPieceSession
    @ObservedObject private var drafts: PolkaDrafts
    /// The piece's title as the library has it.
    let title: String?
    @Binding var panel: PolkaPieceScreen.Panel?

    init(session: PolkaPieceSession, title: String?, panel: Binding<PolkaPieceScreen.Panel?>) {
        self.session = session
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
                PolkaDraftScreen(drafts: drafts, draft: open, piece: title ?? session.piece.title, text: text, list: list).id(open.id)
            }
            if let named = drafts.naming {
                PolkaNameDialog(title: text["polkaDraft.rename"], field: text["polkaDraft.name"], action: text["polkaDraft.rename.save"], text: text, initial: named.name,
                                save: { name in Task { await drafts.rename(named, to: name) } }, close: { drafts.naming = nil })
            }
            PolkaTryNaming(tries: drafts.tries, text: text)
        }
    }

    private func list() {
        PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
        PolkaPencil(session).take(nil)
        panel = .drafts
    }
}
