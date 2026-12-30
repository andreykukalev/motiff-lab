import SwiftUI

/// Where a piece screen's panel stands, one at a time, however the iPad is held (kit rules, «Боковая панель и страница» and
/// «Другие iPad», 25.12; canvas NE-02, NE-24, NE-26): at the right side from under the top bar to the piece's line, the
/// notes beside it, while they keep `size.notes-width-min` of the screen's glass; else, on a mini upright or in half of the
/// screen, a window over the whole width, in the place of the notes, which stay as they are under it. The
/// screen's width decides, never the piece.
struct PolkaPiecePanelLayout: Equatable {
    /// The room between the top bar and the strip.
    let room: CGSize
    let landscape: Bool
    /// The panel's width at the side; nil where it is a window.
    let side: CGFloat?

    /// `density`: how many points the screen has to a millimetre (`ScreenDensity`).
    init(room: CGSize, landscape: Bool, density: CGFloat) {
        self.room = room
        self.landscape = landscape
        let width = room.width >= PolkaMeasure.panelWideFrom ? PolkaSize.panelWidth : PolkaSize.panelWidthNarrow
        side = room.width - width >= PolkaSize.notesWidthMin.points(density) ? width : nil
    }

    /// Whether a `panel` that is seen lies over the content: it is a window.
    func covers(panel seen: Bool) -> Bool { seen && side == nil }

    /// What a panel at the side takes of the notes' room.
    var notesInset: EdgeInsets { EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: side ?? 0) }
}

private struct PolkaPanelLeaveKey: EnvironmentKey {
    static let defaultValue: (() -> Void)? = nil
}

extension EnvironmentValues {
    /// Takes a panel that is a window away from what it covers, for it to come back as it was left (PolkaPieceFrame sets it):
    /// the window's × and pull, and what in a panel shows something in the notes. nil at the side, where they are in view.
    var polkaPanelLeave: (() -> Void)? {
        get { self[PolkaPanelLeaveKey.self] }
        set { self[PolkaPanelLeaveKey.self] = newValue }
    }
}

private struct PolkaPanelBackKey: EnvironmentKey {
    static let defaultValue: PolkaPanelBack? = nil
}

extension EnvironmentValues {
    /// To the panel this one was opened from, by its name («‹ Инструменты», «‹ Ритм»); nil for one that opens by itself.
    var polkaPanelBack: PolkaPanelBack? {
        get { self[PolkaPanelBackKey.self] }
        set { self[PolkaPanelBackKey.self] = newValue }
    }
}

/// A panel in its place: at the side under its header with the ×, in a window under the bar that pulls it down; one opened from
/// another has the way back to it (`EnvironmentValues.polkaPanelBack`) in the row under that bar.
/// Its first frame is marked (`PolkaSpeed.panelFirstFrame`, begun where it was asked for). `footer` holds the buttons
/// at its foot, which stay in view while its content scrolls («Звук записи», B-147); `row` is what stands under the
/// header: a row of the panel's own (the assistant's); `place`, the place it is about, has its row there without it.
struct PolkaPiecePanelHost<Row: View, Content: View, Footer: View>: View {
    let layout: PolkaPiecePanelLayout
    let title: String
    /// The title for VoiceOver where it writes bars in numerals («Знаки в 1–8»); nil: the title.
    var titleSpoken: String?
    let icon: PolkaIconName?
    /// The panel stands as a card of its own beside the notes (the assistant's); nil for one along the whole edge.
    var card: PolkaPanelCard?
    var place: PolkaPanelPlace?
    /// Its content goes from side to side.
    var flush = false
    let row: Row
    let text: UIText
    let close: () -> Void
    /// What the panel does as the window's own bar leaves it.
    var left: () -> Void = {}
    @ViewBuilder let content: Content
    @ViewBuilder let footer: Footer
    @Environment(\.polkaPanelLeave) private var leave
    @Environment(\.polkaPanelBack) private var back
    @Environment(\.polkaPanelLeft) private var stood

    var body: some View {
        PolkaPanel(name: titleSpoken ?? title, row: rows, narrow: layout.side != PolkaSize.panelWidth || card != nil, edged: layout.side != nil && card == nil,
                   flush: flush) {
            let away = PolkaAction(title: text["polkaPiece.closePanel"], perform: goAway)
            if leave == nil {
                PolkaPanelHeader(title: title, titleSpoken: titleSpoken, icon: icon, card: card, close: away)
            } else {
                PolkaPanelWindowBar(title: title, titleSpoken: titleSpoken, icon: icon, card: card, close: away)
            }
        } content: {
            content.background { if let stood { PolkaPanelScroll(left: stood) } }
        } footer: {
            footer
        }
        .modifier(PolkaPanelCardEdge(stands: card != nil && layout.side != nil))
        .accessibilityIdentifier("ml-panel")
        .accessibilityAction(.escape, goAway)
    }

    @ViewBuilder private var rows: some View {
        if back != nil || place != nil { PolkaPanelPlaceRow(place: placed, back: back) }
        row
    }

    /// The place as its row writes it: beside the way back a narrow panel has no room for its swatch (kit rules, «‹ Инструменты»).
    private var placed: PolkaPanelPlace? {
        var placed = place
        if back != nil, layout.side ?? layout.room.width <= PolkaSize.panelWidthNarrow { placed?.swatch = false }
        return placed
    }

    /// By its ×, its pull or VoiceOver's escape.
    private func goAway() {
        guard let leave else { return close() }
        left()
        leave()
    }
}

/// A card beside the notes (kit rules, «Ассистент», 29.12): `size.assistant-card` wide in the panel's place, its corners round, its
/// edge all the way round, over a shadow.
private struct PolkaPanelCardEdge: ViewModifier {
    let stands: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: stands ? PolkaRadius.xl : 0)
        content
            .clipShape(shape)
            // The plate's alone, as a popover's: the clipped panel would cut it off.
            .background { if stands { shape.fill(PolkaColor.paper).polkaShadow(PolkaShadow.popover) } }
            .overlay {
                if stands { shape.strokeBorder(PolkaAssistantMeasure.line, lineWidth: PolkaMeasure.controlBorderWidth).allowsHitTesting(false) }
            }
            .padding(.vertical, stands ? PolkaSpace.sm : 0)
            .padding(.leading, stands ? PolkaSpace.xs : 0)
            .padding(.trailing, stands ? PolkaSpace.sm : 0)
    }
}

extension PolkaPiecePanelHost where Row == EmptyView {
    /// A panel about a `place`, in its row under the header; nil for a panel about none, which has no row.
    init(layout: PolkaPiecePanelLayout, title: String, titleSpoken: String? = nil, icon: PolkaIconName?, place: PolkaPanelPlace? = nil,
         text: UIText, close: @escaping () -> Void, @ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer) {
        self.init(layout: layout, title: title, titleSpoken: titleSpoken, icon: icon, place: place, row: EmptyView(),
                  text: text, close: close, content: content, footer: footer)
    }
}

extension PolkaPiecePanelHost where Row == EmptyView, Footer == EmptyView {
    /// The same with nothing at its foot.
    init(layout: PolkaPiecePanelLayout, title: String, titleSpoken: String? = nil, icon: PolkaIconName?, place: PolkaPanelPlace? = nil,
         flush: Bool = false, text: UIText, close: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.init(layout: layout, title: title, titleSpoken: titleSpoken, icon: icon, place: place, flush: flush, row: EmptyView(),
                  text: text, close: close, content: content, footer: { EmptyView() })
    }
}
