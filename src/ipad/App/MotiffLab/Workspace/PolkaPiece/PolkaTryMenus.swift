import SwiftUI

/// «+ Новая проба» of the sheet's bar, or its sign alone in a narrow window.
struct PolkaNewTryLabel: View {
    let text: UIText
    let named: Bool

    var body: some View {
        HStack(spacing: PolkaSpace.sm) {
            PolkaIcon(.plus, size: PolkaMeasure.iconSmall)
            if named { Text(text["polkaDraft.new"]).fixedSize() }
        }
    }
}

/// A button that opens a list or a panel («Новая проба»): a normal one, on `on` with no frame while that is `open` (kit rules, «Шесть правил вида», 3 and 4:
/// the one black button is the panel's).
struct PolkaOpeningStyle: PolkaPressable {
    let open: Bool

    func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
        if open {
            label
                .polkaText(PolkaType.label)
                .foregroundStyle(PolkaColor.ink)
                .padding(.horizontal, PolkaSpace.lg)
                .frame(minWidth: PolkaSize.touchMin, minHeight: PolkaSize.controlCompact)
                .polkaFace(on: true, pressed: state.pressed, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
                .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.md)
        } else {
            PolkaButtonStyle.look(.normal, place: .panel, state: state) { label }
        }
    }
}

/// A heading inside the windows over the sheet: small and quiet, in ordinary letters (canvas B-32, DR-04).
struct PolkaTryHeading: View {
    let words: String

    var body: some View {
        Text(words).polkaText(PolkaType.labelSm.bolder).foregroundStyle(PolkaColor.textMuted).accessibilityAddTraits(.isHeader)
    }
}

/// What «Новая проба» opens (canvas B-32): the sheet's rows, each to be copied into a new try, and the accompaniments of the place.
struct PolkaNewTryList: View {
    let tries: PolkaDraftTries
    let offers: PolkaDraftOffers
    @ObservedObject var draft: PolkaDraft
    let text: UIText
    /// Opens «Сопровождение».
    let accompany: () -> Void
    let close: () -> Void
    @Environment(\.polkaPopoverWidth) private var room

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            PolkaTryHeading(words: text["polkaDraft.new.copy"])
            PolkaTryCard(items: draft.rows.filter(\.kept), id: \.variant) { row in
                Button {
                    close()
                    tries.copy(row.variant)
                } label: {
                    HStack(spacing: PolkaSpace.sm) {
                        Text(row.title).polkaText(row.own ? PolkaType.handPlace : PolkaType.label).foregroundStyle(row.own ? PolkaColor.pencil : PolkaColor.ink)
                        Text(row.detail).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                        Spacer(minLength: 0)
                        PolkaIcon(.plus, size: PolkaMeasure.iconSmall)
                    }
                    .multilineTextAlignment(.leading)
                    .padding(.horizontal, PolkaSpace.lg)
                    .frame(minHeight: PolkaSize.control)
                }
                .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
                .accessibilityLabel(text.format("polkaDraft.new.of", row.title))
            }
            PolkaAccompanimentTiles(offers: offers, text: text) {
                close()
                accompany()
            }
        }
        .frame(width: min(PolkaToolMeasure.tryNew, room ?? .infinity))
        .task { await offers.read() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-draft-copies")
    }
}

/// A try's «•••» (canvas B-33): the menu stands at the button the page drew, over the sheet and as large as it.
struct PolkaTryMenu: View {
    @ObservedObject var tries: PolkaDraftTries
    let draft: PolkaDraft
    let text: UIText

    var body: some View {
        let button = tries.menu?.button ?? .zero
        Color.clear
            .frame(width: button.width, height: button.height)
            .polkaPopover(isPresented: Binding { tries.menu != nil } set: { if !$0 { tries.menu = nil } }) {
                if let row = draft.rows.first(where: { $0.variant == tries.menu?.variant }) { items(row) }
            }
            .offset(x: button.minX, y: button.minY)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func items(_ row: PolkaDraftRow) -> some View {
        PolkaMenuItems {
            ForEach(row.actions, id: \.self) { action in
                PolkaMenuItem(title: text["polkaDraft.try.\(action.rawValue)"], detail: action == .back ? text["polkaDraft.try.back.line"] : nil,
                              sign: icon(action), danger: action == .remove, close: { tries.menu = nil }, action: { perform(action, row) })
                    .accessibilityIdentifier("ml-try-\(action.rawValue)")
            }
        }
        .frame(width: PolkaToolMeasure.tryMenu)
    }

    private func icon(_ action: PolkaDraftRow.Action) -> PolkaIconName {
        switch action {
        case .name: .pencil
        case .copy: .plus
        case .back: .undo
        case .remove: .trash
        }
    }

    private func perform(_ action: PolkaDraftRow.Action, _ row: PolkaDraftRow) {
        switch action {
        case .name: tries.naming = row
        case .copy: tries.copy(row.variant)
        case .back: tries.back(row.variant)
        case .remove: tries.remove(row)
        }
    }
}

/// The dialog of a try's name; empty, it is «Проба 2» again.
struct PolkaTryNaming: View {
    @ObservedObject var tries: PolkaDraftTries
    let text: UIText

    var body: some View {
        if let named = tries.naming {
            PolkaNameDialog(title: text["polkaDraft.try.name"], field: text["polkaDraft.name"], action: text["polkaDraft.rename.save"], text: text,
                            initial: named.own ? named.title : "", mayBeEmpty: true, save: { tries.name(named.variant, $0) }, close: { tries.naming = nil })
        }
    }
}
