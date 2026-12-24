import SwiftUI

/// The panel's height in portrait as the musician chose it (kit rules, «Панель в книжной, кнопка «Выше или ниже»»): the
/// normal one, the high one, or where a drag of its edge left it. The screen keeps the choice through a turn of the iPad.
enum PolkaPanelHeight: Equatable {
    case normal
    case high
    case dragged(CGFloat)
}

/// Where the side panel stands (kit rules, «Области»: one at a time, it moves the notes aside and never covers them):
/// in landscape on the right, 376 wide, between the top bar and the strip (B-65); in portrait from the bottom over the full
/// width, its height the musician's: «Выше или ниже» in its header goes between the normal height (`size.panel-portrait`,
/// P-02: the notes and the panel share the screen about in half, so in a lower room, a half or a third of the screen or a
/// mini, the panel takes no more than half of it, E-polka-panel-6) and the high one, which leaves above it one system of
/// notes, the one with the current place. A drag of its grab handle sets any height between its header and the notes'
/// header-high least.
struct PolkaPiecePanelLayout: Equatable {
    /// The room between the top bar and the strip.
    let room: CGSize
    let landscape: Bool
    var chosen = PolkaPanelHeight.normal
    /// The height of the system of notes with the current place, in the notes' view as the page drew it
    /// (`PolkaPiecePlaceLineReader`); nil until it is read.
    var line: CGFloat?

    /// The panel's height in portrait.
    var height: CGFloat {
        let wanted = switch chosen {
        case .normal: normal
        case .high: high
        case .dragged(let height): height
        }
        return min(max(wanted, least), most)
    }

    /// The normal height: the kit's where it leaves the notes what they have over it on the kit's iPad (`notesPortrait`);
    /// in a room a little lower the notes keep that and the panel gives; in one lower than twice that each has half.
    /// The high one: the room less the system with the place, never under the normal one (E-polka-panel-2); the normal one
    /// until the system is read.
    var normal: CGFloat { min(PolkaSize.panelPortrait, room.height - min(Self.notesPortrait, room.height / 2)) }
    var high: CGFloat { line.map { max(room.height - $0, normal) } ?? normal }
    var least: CGFloat { PolkaSize.panelHeader + PolkaSize.panelContext }
    var most: CGFloat { max(room.height - PolkaSize.panelHeader, least) }

    /// The iPad's own bars on the kit's iPad upright: the status bar's 32 and the home indicator's 20.
    static let ownBars: CGFloat = 32 + 20
    /// The notes' height over the kit's panel on the kit's iPad upright (834×1194): its screen less the iPad's own bars,
    /// the piece screen's and the panel.
    static let notesPortrait = PolkaSize.screenPortrait.height - ownBars - PolkaSize.topbar - PolkaSize.stripRest
        - PolkaSize.shelfPortrait - PolkaSize.panelPortrait

    /// What «Выше или ниже» chooses: the other of the two; after a drag, the high one from below their middle
    /// (E-polka-panel-3).
    var toggled: PolkaPanelHeight {
        switch chosen {
        case .normal: .high
        case .high: .normal
        case .dragged(let height): height < (normal + high) / 2 ? .high : .normal
        }
    }

    /// The notes' room the panel leaves: its width beside it in landscape, its height above it in portrait.
    var notesInset: EdgeInsets {
        landscape ? EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: PolkaSize.panelWidth)
            : EdgeInsets(top: 0, leading: 0, bottom: height, trailing: 0)
    }
}

/// A panel in its place, with what portrait adds: the grab handle on its top edge and «Выше или ниже» in its header.
/// Its first frame is marked (`PolkaSpeed.panelFirstFrame`, begun where it was asked for). `footer` holds the buttons
/// at its foot, which stay in view while its content scrolls («Звук записи», B-147); `row` is what stands under the
/// header: the place the panel is about, or a row of the panel's own (the assistant's).
struct PolkaPiecePanelHost<Row: View, Content: View, Footer: View>: View {
    let layout: PolkaPiecePanelLayout
    let title: String
    /// The title for VoiceOver where it writes bars in numerals («Знаки в 1–8»); nil: the title.
    var titleSpoken: String?
    let icon: PolkaIconName?
    var brassIcon = false
    let row: Row
    let text: UIText
    let close: () -> Void
    let resize: (PolkaPanelHeight) -> Void
    @ViewBuilder let content: Content
    @ViewBuilder let footer: Footer
    @State private var dragFrom: CGFloat?

    var body: some View {
        PolkaPanel(title: title, titleSpoken: titleSpoken, icon: icon, brassIcon: brassIcon, row: row, edge: layout.landscape ? .leading : .top,
                   close: PolkaAction(title: text["polkaPiece.closePanel"], perform: close)) { narrow in
            if !layout.landscape { higherOrLower(narrow: narrow) }
        } content: {
            content
        } footer: {
            footer
        }
        .accessibilityIdentifier("ml-panel")
        .frame(width: layout.landscape ? PolkaSize.panelWidth : nil, height: layout.landscape ? nil : layout.height)
        .overlay(alignment: .top) { if !layout.landscape { grab } }
    }

    private func higherOrLower(narrow: Bool) -> some View {
        let words = text["polkaPiece.higherLower"]
        return Button(narrow ? words.polkaInTwo : words) { resize(layout.toggled) }
            .buttonStyle(.polka(.normal, place: .panel))
            .accessibilityLabel(text["polkaPiece.higherLower.spoken"])
    }

    /// The grab handle (P-02: 40×5 in `control-border` over the panel's top edge), taken within a touch target.
    private var grab: some View {
        Capsule()
            .fill(PolkaColor.controlBorder)
            .frame(width: PolkaMeasure.grabWidth, height: PolkaMeasure.grabHeight)
            .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
            .contentShape(Rectangle())
            .offset(y: -PolkaSize.touchMin / 2)
            .gesture(
                DragGesture()
                    .onChanged { drag in
                        let from = dragFrom ?? layout.height
                        dragFrom = from
                        resize(.dragged(from - drag.translation.height))
                    }
                    .onEnded { _ in dragFrom = nil }
            )
            .accessibilityHidden(true)
    }
}

extension PolkaPiecePanelHost where Row == PolkaPanelPlaceRow? {
    /// A panel about a `place`, in its row under the header; nil for a panel about none, which has no row.
    init(layout: PolkaPiecePanelLayout, title: String, titleSpoken: String? = nil, icon: PolkaIconName?, place: PolkaPanelPlace? = nil,
         text: UIText, close: @escaping () -> Void, resize: @escaping (PolkaPanelHeight) -> Void,
         @ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer) {
        self.init(layout: layout, title: title, titleSpoken: titleSpoken, icon: icon, row: place.map { PolkaPanelPlaceRow(place: $0) },
                  text: text, close: close, resize: resize, content: content, footer: footer)
    }
}

extension PolkaPiecePanelHost where Row == PolkaPanelPlaceRow?, Footer == EmptyView {
    /// The same with nothing at its foot.
    init(layout: PolkaPiecePanelLayout, title: String, titleSpoken: String? = nil, icon: PolkaIconName?, place: PolkaPanelPlace? = nil,
         text: UIText, close: @escaping () -> Void, resize: @escaping (PolkaPanelHeight) -> Void, @ViewBuilder content: () -> Content) {
        self.init(layout: layout, title: title, titleSpoken: titleSpoken, icon: icon, place: place, text: text, close: close, resize: resize,
                  content: content, footer: { EmptyView() })
    }
}
