import SwiftUI

/// «Сравнить» on the draft's shelf (canvas B-11, DR-04, DR-06; instruction of 29.12, part 3): the button turns the comparison with what is written on
/// and off, «^» opens the choice of the try and of how the two take turns. Pale while the one try is as written.
struct PolkaDraftComparePlate: View {
    @ObservedObject var draft: PolkaDraft
    let text: UIText
    @State private var open = false

    var body: some View {
        let nothing = PolkaDraftChoice.tries(of: draft.rows).isEmpty
        PolkaShelfPlate(icon: .compare, title: text["polkaDraft.compare"], on: draft.choice.comparing, unavailable: nothing ? text["polkaDraft.compare.none"] : nil,
                        press: draft.toggleComparison, more: PolkaAction(title: text["polkaDraft.compare.choose"]) {
                            PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
                            open.toggle()
                        }, moreOpen: open, id: "ml-draft-compare")
            .polkaPopover(isPresented: $open, arrowEdge: .bottom) { PolkaDraftCompareChoice(draft: draft, text: text) }
            // The tries went, and the choice of them.
            .onChange(of: nothing) { if nothing { open = false } }
    }
}

/// The window of «^»: with which try, and how to take turns. A touch acts at once, and turns the comparison on.
private struct PolkaDraftCompareChoice: View {
    @ObservedObject var draft: PolkaDraft
    let text: UIText
    @Environment(\.polkaPopoverWidth) private var room

    var body: some View {
        let chosen = draft.choice.partner(in: draft.rows)
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            HStack(spacing: PolkaSpace.md) {
                Text(text["polkaDraft.written"]).polkaText(PolkaType.label.bolder).foregroundStyle(PolkaColor.ink)
                PolkaIcon(.swap, size: PolkaMeasure.iconMedium).foregroundStyle(PolkaColor.textMuted)
                Text(text["polkaDraft.compare.with"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            PolkaTryCard(items: PolkaDraftChoice.tries(of: draft.rows), id: \.variant) { row in
                PolkaDraftCompareRow(row: row, chosen: row.variant == chosen?.variant) { draft.compare(with: row.variant) }
            }
            PolkaPanelHeading(title: text["polkaDraft.compare.how"]).padding(.top, PolkaSpace.sm)
            HStack(spacing: PolkaSpace.md) {
                ForEach(PolkaDraftChoice.Turns.allCases, id: \.self) { turns in
                    PolkaDraftTurnsTile(turns: turns, chosen: draft.choice.turns(in: draft.rows) == turns,
                                        unavailable: PolkaDraftChoice.can(turns, with: chosen) ? nil : text["polkaDraft.compare.bars.none"], text: text) {
                        draft.compare(turns: turns)
                    }
                }
            }
        }
        .padding(PolkaSpace.xs)
        // The canvas's width with the popover's own margins; a narrow window's where that is less.
        .frame(width: min(PolkaShelfMeasure.comparePanel - 2 * PolkaSpace.sm, room ?? .infinity))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-draft-compare-choice")
    }
}

/// A try to compare with: its name and its bars, «≠» before those that are not the piece's.
private struct PolkaDraftCompareRow: View {
    let row: PolkaDraftRow
    let chosen: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: PolkaSpace.md) {
                PolkaChoiceMark(chosen: chosen)
                PolkaDraftRowName(row: row, style: PolkaType.label)
                Spacer(minLength: 0)
                Text(row.sizeShown).polkaText(PolkaType.labelSm).foregroundStyle(PolkaColor.textMuted).monospacedDigit().fixedSize()
            }
            .padding(.horizontal, PolkaSpace.md)
        }
        .buttonStyle(PolkaChoiceRowStyle(chosen: chosen, framed: false))
        .background(chosen ? PolkaColor.band : Color.clear)
        .accessibilityLabel(row.spoken)
        .polkaSelected(chosen)
    }
}

/// One way to take turns, its picture over its name; dashed and pale where the try's bars do not let it.
private struct PolkaDraftTurnsTile: View {
    let turns: PolkaDraftChoice.Turns
    let chosen: Bool
    let unavailable: String?
    let text: UIText
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: PolkaSpace.md) {
                PolkaSign(turns == .whole ? .turnsWhole : .turnsBars,
                          size: CGSize(width: PolkaShelfMeasure.comparePictureWidth, height: PolkaShelfMeasure.comparePictureHeight))
                Text(text["polkaDraft.compare.\(turns.rawValue)"]).polkaText(chosen ? PolkaType.label.bolder : PolkaType.label)
            }
            .frame(maxWidth: .infinity, minHeight: PolkaShelfMeasure.compareTile)
        }
        .buttonStyle(PolkaDraftTurnsStyle(chosen: chosen))
        .polkaUnavailable(unavailable)
        .polkaSelected(chosen)
        .accessibilityIdentifier("ml-draft-turns-\(turns.rawValue)")
    }
}

private struct PolkaDraftTurnsStyle: PolkaPressable {
    let chosen: Bool

    func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.lg)
        let line = StrokeStyle(lineWidth: chosen ? PolkaMeasure.placeEdge : PolkaMeasure.controlBorderWidth,
                               dash: state.enabled ? [] : [PolkaMeasure.placeOfferDash, PolkaMeasure.placeOfferDashGap])
        return label
            .foregroundStyle(state.enabled ? PolkaColor.ink : PolkaColor.nodata)
            .background(chosen ? PolkaColor.band : state.pressed ? state.pressFill : PolkaColor.paper, in: shape)
            .overlay { shape.strokeBorder(chosen ? PolkaColor.edge : PolkaColor.controlBorder, style: line).allowsHitTesting(false) }
            .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.lg)
    }
}

/// A row's name in `style`, or in the musician's hand where it is their own.
struct PolkaDraftRowName: View {
    let row: PolkaDraftRow
    let style: PolkaTextStyle

    var body: some View {
        Text(row.title).polkaText(row.own ? PolkaType.handPlace : style)
            .foregroundStyle(row.own ? PolkaColor.pencil : PolkaColor.ink)
            .lineLimit(1)
    }
}

/// The two compared in the middle of the shelf, in the place of the row and of the arrows beside it (canvas DR-04, DR-06): what is written and the
/// try, over how they take turns. A touch opens the list of the rows.
struct PolkaDraftPair: View {
    let written: PolkaDraftRow
    let made: PolkaDraftRow
    let turns: PolkaDraftChoice.Turns
    let text: UIText
    let listOpen: Bool
    let list: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.xl)
        let name = PolkaType.tempo.sized(PolkaShelfMeasure.pairName)
        Button(action: list) {
            VStack(spacing: PolkaSpace.xs) {
                HStack(spacing: PolkaSpace.sm) {
                    PolkaDraftRowName(row: written, style: name).layoutPriority(1)
                    PolkaIcon(.swap, size: PolkaShelfMeasure.pairSign).foregroundStyle(PolkaColor.edge)
                    PolkaDraftRowName(row: made, style: name)
                }
                HStack(spacing: PolkaSpace.xxs) {
                    Text(text["polkaDraft.compare.\(turns.rawValue)"]).polkaText(PolkaType.caption)
                    PolkaIcon(listOpen ? .down : .up, size: PolkaShelfMeasure.up)
                }
                .foregroundStyle(PolkaColor.textMuted)
            }
            .padding(.horizontal, PolkaSpace.sm)
            .frame(maxWidth: .infinity, minHeight: PolkaSize.reach)
            .contentShape(Rectangle())
        }
        .buttonStyle(PolkaPlaceBlockStyle())
        .background(PolkaColor.band, in: shape)
        .overlay { shape.strokeBorder(PolkaColor.edge, lineWidth: PolkaMeasure.placeEdge).allowsHitTesting(false) }
        .frame(maxWidth: PolkaShelfMeasure.pair)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityLabel(text.format("polkaDraft.sounds.both", written.title, made.title, text["polkaDraft.compare.\(turns.rawValue)"]))
        .accessibilityHint(text["polkaDraft.rows"])
        .accessibilityIdentifier("ml-draft-pair")
    }
}
