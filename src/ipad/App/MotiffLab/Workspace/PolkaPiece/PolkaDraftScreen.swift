import SwiftUI

/// The sheet of a draft over the piece (canvas B-11, B-29, DR-21…DR-23; brief 4.10): a window from the screen's top edge that its bar pulls
/// down, in the piece screen's one frame (PolkaPieceFrame): what draft it is and of what, its rows of notes
/// (PolkaDraftSheet), the shelf, and the metronome's panel. A touch of the paper puts all but the notes away. It
/// only places; the rows, the sound and the panels are the draft's (PolkaDraft).
struct PolkaDraftScreen: View {
    let drafts: PolkaDrafts
    @ObservedObject var draft: PolkaDraft
    /// The piece's title.
    let piece: String
    let text: UIText
    /// Opens «Черновики пьесы» once the sheet is closed.
    let list: () -> Void
    @State private var metronome = false
    /// How much larger than usual the words are read.
    @ScaledMetric(relativeTo: .body) private var scale: Double = 1

    var body: some View {
        GeometryReader { proxy in
            let safe = proxy.safeAreaInsets
            PolkaPanelsReader(panels: draft.panels, content: screen)
                .polkaWholeWindow(true, seen: true, top: safe.top, screen: safe.top + proxy.size.height + safe.bottom) { EmptyView() }
        }
        .accessibilityAction(.escape, close)
    }

    private func close() { drafts.close() }

    private func screen(away: Bool) -> some View {
        PolkaPieceFrame(panelOpen: metronome, leave: { metronome = false }, away: away, bringBack: draft.panels.bringBack) { _ in
            PolkaDraftBar(drafts: drafts, draft: draft, piece: piece, text: text, list: list, close: close).polkaAway(away, slides: true)
        } content: { _, _ in
            ZStack {
                PolkaColor.page
                PolkaDraftSheetView(sheet: draft.sheet)
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { draft.looks(text: scale, width: $0) }
                    .onChange(of: scale) { draft.looks(text: scale) }
                if let problem = draft.problem { PolkaMissingLine(words: problem).padding(PolkaSpace.xl).polkaOnPage() }
            }
            .overlay(alignment: .bottom) { PolkaDraftTells(drafts: drafts, told: drafts.told, text: text) }
        } panel: { layout in
            if metronome {
                PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.metronome"], icon: .metro, row: PolkaMetronomeWith(text: text),
                                    text: text, close: { metronome = false }) { PolkaMetronomePanel(text: text) }
            }
        } strip: {
        } shelf: {
            PolkaDraftShelf(draft: draft, text: text, metronomeOpen: $metronome)
        } over: {
        }
    }
}

/// The sheet's top bar (DR-21): «Черновик», its name, the piece and the bars it is of, «⋯» and the ×.
private struct PolkaDraftBar: View {
    let drafts: PolkaDrafts
    @ObservedObject var draft: PolkaDraft
    let piece: String
    let text: UIText
    let list: () -> Void
    let close: () -> Void

    var body: some View {
        PolkaWindowBar(height: PolkaSize.topbar, close: PolkaAction(title: text["polkaDraft.close"], perform: close)) {
            HStack(spacing: PolkaSpace.sm) {
                // As wide as «⋯» and the × at the other end: the words stand in the middle of the bar.
                Color.clear.frame(width: 2 * PolkaSize.control, height: 0).accessibilityHidden(true)
                ViewThatFits(in: .horizontal) {
                    words(whole: true)
                    words(whole: false)
                }
                .frame(maxWidth: .infinity)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .accessibilityElement(children: .ignore)
                .accessibilityAddTraits(.isHeader)
                .accessibilityLabel(spoken)
                PolkaMoreButton(name: text["polkaDraft.more"]) { more($0) }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-draft-bar")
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
            PolkaOnLine { PolkaPieceTold(notice: shown, text: text, bringBack: drafts.undoMade) }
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
        }
    }

    private func list() {
        PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
        PolkaPencil(session).take(nil)
        panel = .drafts
    }
}
