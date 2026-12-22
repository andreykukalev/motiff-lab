import SwiftUI

/// «Метка» on the notes' shelf (kit «Полка», «Метки приёмов»; canvas T-01; Andrei's answer 3 of 21.12): in its own
/// slot on the left, right after the place's block and the kit's 20 from its cross, only while a place is chosen. It
/// opens «Метка приёма» above the shelf (PolkaLabelPicker): the place's labels, checked, then the names last used;
/// a touch puts a label on the place or takes it off. It is lit while the place has a label.
struct PolkaPieceLabelButton: View {
    /// What the button adds to the shelf's left group: the gap from the cross and its own target.
    static let width = PolkaSpace.xl + PolkaSize.reach

    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var labels: PolkaPieceLabelsModel
    @ObservedObject var catalogue: LabelCatalogue
    /// Whether «Метка приёма» is open, and «Найти или написать свою метку», which opens the dialog to type in.
    @Binding var open: Bool
    let write: () -> Void

    init(session: PolkaPieceSession, catalogue: LabelCatalogue, open: Binding<Bool>, write: @escaping () -> Void) {
        self.session = session
        labels = session.labels
        self.catalogue = catalogue
        _open = open
        self.write = write
    }

    var body: some View {
        let text = session.text
        let on = labels.places.names(at: session.placeTicks)
        PolkaShelfIconButton(icon: .mtag, title: text["polkaPiece.label"],
                             hint: text[on.isEmpty ? "polkaPiece.label.hint" : "polkaPiece.label.hint.on"], selected: open || !on.isEmpty,
                             iconSize: PolkaMeasure.iconShelfEdge) {
            if !open { PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame) }
            open.toggle()
        }
        .accessibilityValue(on.joined(separator: ", "))
        .accessibilityIdentifier("ml-label")
        .padding(.leading, PolkaSpace.xl)
        .polkaPopover(isPresented: $open, arrowEdge: .bottom) {
            PolkaLabelPicker(title: PolkaPieceLabelButton.title(session), on: on, recent: catalogue.listed.recent, text: text,
                             toggle: session.toggleLabel, write: write)
        }
    }

    /// «Метка приёма · такты 10–13»: the popover's and the dialog's title, for the chosen place.
    @MainActor
    static func title(_ session: PolkaPieceSession) -> String {
        guard let place = session.score.selectionModel.selection else { return session.text["polkaPiece.label.title"] }
        return session.text.format("polkaPiece.label.title.place", session.bars(place.firstBar, place.lastBar))
    }
}

/// «Найти или написать свою метку» over the piece's screen (PolkaLabelWriting), for the chosen place: what is typed is
/// searched among the library's labels by music-core, and a touch puts a label on the place or takes it off.
struct PolkaPieceLabelWriting: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var labels: PolkaPieceLabelsModel
    let catalogue: LabelCatalogue
    let close: () -> Void

    init(session: PolkaPieceSession, catalogue: LabelCatalogue, close: @escaping () -> Void) {
        self.session = session
        labels = session.labels
        self.catalogue = catalogue
        self.close = close
    }

    var body: some View {
        PolkaLabelWriting(title: PolkaPieceLabelButton.title(session), on: labels.places.names(at: session.placeTicks),
                          text: session.text, search: catalogue.search, toggle: session.toggleLabel, close: close)
    }
}

/// The menu of a labelled place's sign (kit «Полка», «Метки приёмов»; canvas T-02; brief 4.11.10), over the notes
/// beside the sign, so it does not cover the place: «Все места «…»» with how many places carry the label, «Ещё
/// метка этому месту», «Снять метку с этого места». A place with several labels has «Все места» and «Снять метку»
/// for each by its name. A touch beside the menu closes it; VoiceOver reads it as modal and its escape closes it.
struct PolkaPieceLabelMenu: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var labels: PolkaPieceLabelsModel
    /// «Все места «…»»: the library's list of the label's places.
    let all: (String) -> Void
    /// «Ещё метка этому месту»: «Метка приёма» of the place.
    let another: () -> Void
    @State private var size = CGSize.zero

    init(session: PolkaPieceSession, all: @escaping (String) -> Void, another: @escaping () -> Void) {
        self.session = session
        labels = session.labels
        self.all = all
        self.another = another
    }

    private var text: UIText { session.text }

    var body: some View {
        if let menu = labels.menu, let place = labels.places.place(at: menu.place) {
            GeometryReader { proxy in
                let origin = Self.origin(sign: menu.sign, size: size, room: proxy.size)
                ZStack(alignment: .topLeading) {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture(perform: session.closeLabelMenu)
                        .accessibilityHidden(true)
                    plate(menu, names: place.names)
                        .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
                        .offset(x: origin.x, y: origin.y)
                        // Not drawn until it has laid itself out, so it never shows at another place.
                        .opacity(size == .zero ? 0 : 1)
                }
            }
        }
    }

    /// Where the menu stands: beside the sign, to its right, or to its left where the right has no room for it, by
    /// the kit's small spacing, its top at the sign's; within the notes' room, so it is never cut.
    nonisolated static func origin(sign: CGRect, size: CGSize, room: CGSize, gap: CGFloat = PolkaSpace.sm) -> CGPoint {
        let right = sign.maxX + gap
        let left = sign.minX - gap - size.width
        let x = right + size.width + gap <= room.width || left < gap ? right : left
        return CGPoint(x: min(max(x, gap), max(room.width - size.width - gap, gap)),
                       y: min(max(sign.minY, gap), max(room.height - size.height - gap, gap)))
    }

    private func plate(_ menu: PolkaPieceLabelsModel.Menu, names: [String]) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.lg)
        let counts = labels.catalogue?.listed.labels ?? []
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(names, id: \.self) { name in
                row(.mtag, text.format("polkaPiece.label.all", name),
                    detail: counts.first { $0.name == name }.map { text.count("polkaPiece.label.places", $0.places) }) {
                    session.closeLabelMenu()
                    all(name)
                }
                PolkaRule()
            }
            row(.plus, text["polkaPiece.label.another"]) {
                session.closeLabelMenu()
                another()
            }
            ForEach(names, id: \.self) { name in
                PolkaRule()
                row(.x, names.count == 1 ? text["polkaPiece.label.remove"] : text.format("polkaPiece.label.remove.named", name), danger: true) {
                    session.takeLabelOff(name, from: menu.place)
                }
            }
        }
        .frame(width: PolkaMeasure.labelMenuWidth, alignment: .leading)
        .background(PolkaColor.paper, in: shape)
        .clipShape(shape)
        .polkaShadow(PolkaShadow.popover)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text.format("polkaPiece.label.menu", names.joined(separator: ", ")))
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, session.closeLabelMenu)
        .accessibilityIdentifier("ml-label-menu")
    }

    /// A row of the menu: its icon, its words and what is under them, `label-menu-row` high or more; the one that
    /// takes a label off in `danger`.
    private func row(_ icon: PolkaIconName, _ title: String, detail: String? = nil, danger: Bool = false,
                     _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: PolkaSpace.md) {
                PolkaIcon(icon, size: PolkaMeasure.iconMedium)
                VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                    Text(title).polkaText(PolkaType.label)
                    if let detail {
                        Text(detail).polkaText(PolkaType.small).foregroundStyle(PolkaColor.textMuted).monospacedDigit()
                    }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .foregroundStyle(danger ? PolkaColor.danger : PolkaColor.ink)
            .padding(.horizontal, PolkaSpace.lg)
            .padding(.vertical, PolkaSpace.sm)
            .frame(maxWidth: .infinity, minHeight: PolkaMeasure.labelMenuRow, alignment: .leading)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: 0))
        .accessibilityLabel([title, detail].compactMap { $0 }.joined(separator: ", "))
    }
}
