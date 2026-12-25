import SwiftUI

/// What «Метка приёма» opened over the shelf hangs from: the label's sign that was touched, or the place in the shelf's middle,
/// from whose panel the first label is put.
enum PolkaLabelPickerSource {
    case sign, place
}

/// «Метка» on the notes' shelf (kit «Полка», «Метки приёмов»; canvas T-01), at the left of the first arrow
/// (PolkaPieceShelfSlot), only while the chosen place has a label: a touch opens «Метка приёма» above the shelf. It is lit
/// only while that is open (Andrei, 25.12: lit after it, it read as a window still open).
struct PolkaPieceLabelButton: View {
    let session: PolkaPieceSession
    let catalogue: LabelCatalogue
    /// The labels on the chosen place.
    let names: [String]
    let width: CGFloat
    /// Whether «Метка приёма» is open here.
    @Binding var open: Bool

    var body: some View {
        let text = session.text
        PolkaShelfIconButton(icon: .mtag, title: text["polkaPiece.label"], hint: text["polkaPiece.label.hint"], selected: open,
                             size: CGSize(width: width, height: PolkaSize.reach), iconSize: PolkaMeasure.iconShelfEdge) {
            if !open { PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame) }
            open.toggle()
        }
        .accessibilityValue(names.joined(separator: ", "))
        .accessibilityIdentifier("ml-label")
        .polkaPopover(isPresented: $open, arrowEdge: .bottom) { PolkaPieceLabelPicker(session: session, catalogue: catalogue) }
    }
}

/// «Метка приёма» of the chosen place (PolkaLabelPicker) with the piece's labels and the library's. What is told of the
/// labels while it is open, «Метка снята» with «Вернуть», stands over its title: the line over the shelf lies under it
/// (PolkaPieceLine), and it stands on the shelf, so nothing in it moves (E-label-21).
struct PolkaPieceLabelPicker: View {
    let session: PolkaPieceSession
    @ObservedObject var labels: PolkaPieceLabelsModel
    @ObservedObject var catalogue: LabelCatalogue
    @ObservedObject private var told: PolkaTold
    @Environment(\.polkaPopoverWidth) private var room

    init(session: PolkaPieceSession, catalogue: LabelCatalogue) {
        self.session = session
        labels = session.labels
        self.catalogue = catalogue
        told = session.told
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            if told.notice?.ofLabels == true { PolkaPieceTells(session: session, openNotes: {}) }
            PolkaLabelPicker(title: Self.title(session), on: labels.places.names(at: session.labels.placeTicks), recent: catalogue.listed.recent,
                             text: session.text, search: catalogue.search, toggle: session.labels.toggle)
        }
        .frame(width: PolkaLabelPicker.width(in: room), alignment: .leading)
    }

    /// «Метка приёма · 10–13»: the popover's title, for the chosen place.
    @MainActor
    static func title(_ session: PolkaPieceSession) -> String {
        guard let place = session.score.selectionModel.selection else { return session.text["polkaPiece.label.title"] }
        return session.text.format("polkaPiece.label.title.place", session.address(of: place).text)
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
                        .onTapGesture(perform: session.labels.closeMenu)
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
                row(.mtag, PolkaLabelWords.allPlaces(name, text),
                    detail: counts.first { $0.name == name }.map { text.count("polkaPiece.label.places", $0.places) }) {
                    session.labels.closeMenu()
                    all(name)
                }
                PolkaRule()
            }
            row(.plus, text["polkaPiece.label.another"]) {
                session.labels.closeMenu()
                another()
            }
            ForEach(names, id: \.self) { name in
                PolkaRule()
                row(.x, PolkaLabelWords.remove(name, among: names, text), danger: true) {
                    session.labels.takeOff(name, from: menu.place)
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
        .accessibilityAction(.escape, session.labels.closeMenu)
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
