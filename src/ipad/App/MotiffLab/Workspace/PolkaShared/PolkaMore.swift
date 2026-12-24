import SwiftUI

/// «Ещё» at the top bar's end (canvas B-102), on the notes' screen and the recording's: the button and what it opens
/// under it, which gets the way to close it.
struct PolkaMoreButton<Content: View>: View {
    /// What VoiceOver calls the button.
    let name: String
    @ViewBuilder let content: (_ close: @escaping () -> Void) -> Content
    @State private var open = false

    var body: some View {
        Button {
            PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
            open = true
        } label: {
            PolkaIcon(.more, size: PolkaMeasure.iconLarge).frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle())
        .accessibilityLabel(name)
        .help(name)
        .polkaPopover(isPresented: $open) {
            content { open = false }
        }
    }
}

/// The heading of a group in what a top bar's button opens, «Ещё» (B-102: «Как читать») and the materials' menu
/// (B-75: «Ноты», «Оригиналы»): `overline`, `text-muted`, at the rows' inset, a header for VoiceOver.
struct PolkaMoreHeading: View {
    let words: String

    var body: some View {
        Text(words).polkaText(PolkaType.overline).foregroundStyle(PolkaColor.textMuted)
            .padding(.horizontal, PolkaSpace.sm)
            .accessibilityAddTraits(.isHeader)
    }
}

/// The groups of «Ещё» (B-102, PD-06): side by side, each its own width with the kit's gap on both sides of the rule between
/// them, in a narrow window one under the other; `foot`, what is of neither, under both.
struct PolkaMoreGroups<Piece: View, Reading: View, Foot: View>: View {
    @ViewBuilder let piece: Piece
    @ViewBuilder let reading: Reading
    @ViewBuilder let foot: Foot
    @Environment(\.polkaPopoverWidth) private var room

    private static var wide: CGFloat { PolkaMeasure.morePieceWidth + 2 * PolkaSpace.sm + PolkaSize.lineWidth + PolkaSize.panelWidth }

    var body: some View {
        if (room ?? 0) >= Self.wide {
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                HStack(alignment: .top, spacing: PolkaSpace.sm) {
                    group { piece }.frame(width: PolkaMeasure.morePieceWidth)
                    group { reading }.frame(width: PolkaSize.panelWidth)
                        .padding(.leading, PolkaSpace.sm + PolkaSize.lineWidth)
                        .overlay(alignment: .leading) {
                            Rectangle().fill(PolkaColor.hair).frame(width: PolkaSize.lineWidth).accessibilityHidden(true)
                        }
                }
                foot
            }
            .frame(width: Self.wide)
        } else {
            VStack(alignment: .leading, spacing: PolkaSpace.lg) {
                group { piece }
                group {
                    reading
                    foot
                }
            }
            .frame(width: min(PolkaSize.panelWidth, room ?? .infinity))
        }
    }

    private func group<Rows: View>(@ViewBuilder _ rows: () -> Rows) -> some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm, content: rows)
    }
}

/// A row of a group with a choice, in the group's `Grid`: its name in the first column, its choice in the second, at the
/// row's end. `under`, the choice stands under its name across both columns, where a large text leaves no room beside it.
struct PolkaMoreChoice<Choice: View>: View {
    let name: String
    var under = false
    @ViewBuilder let choice: Choice

    var body: some View {
        let title = Text(name).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).accessibilityHidden(true)
        if under {
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                title
                choice
            }
            .padding(.horizontal, PolkaSpace.sm)
        } else {
            GridRow {
                title.padding(.leading, PolkaSpace.sm)
                choice
                    .gridColumnAlignment(.trailing)
                    .padding(.trailing, PolkaSpace.sm)
            }
        }
    }
}

/// A row of a group that closes «Ещё» and opens what it names, under its rule (B-102).
struct PolkaMoreRow: View {
    let title: String
    let sign: PolkaMoreItem.Sign
    let close: () -> Void
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            PolkaRule()
            PolkaMoreItem(title: title, sign: sign, close: close, action: action)
        }
    }
}

/// A row of «Ещё» that closes it and opens what it names, its name alone and an arrow at its end (B-102), on the notes' screen and the
/// recording's; in «Ещё» with its sign in a round `surface-3` tile at its start (B-102; answer 5 of 18.12), a kit icon
/// or, where the kit has none, the canvas's sign. While it cannot act (`polkaUnavailable` round it) its name, arrow and
/// sign are `nodata` (kit rules, «Недоступное»).
struct PolkaMoreItem: View {
    /// The sign at a row's start: a kit icon, or the canvas's where the kit has none.
    enum Sign {
        case icon(PolkaIconName)
        case canvas(PolkaSignName)

        /// It drawn `size` wide and high, in the colour of the words round it.
        @ViewBuilder func drawn(_ size: CGFloat) -> some View {
            switch self {
            case .icon(let name): PolkaIcon(name, size: size)
            case .canvas(let name): PolkaSign(name, size: CGSize(width: size, height: size))
            }
        }
    }

    let title: String
    var sign: Sign?
    /// It takes something away («Удалить разговор», B-132): its words and sign in `danger`.
    var danger = false
    let close: () -> Void
    let action: () -> Void
    @Environment(\.isEnabled) private var enabled

    private var ink: Color { !enabled ? PolkaColor.nodata : danger ? PolkaColor.danger : PolkaColor.ink }

    var body: some View {
        Button {
            close()
            action()
        } label: {
            HStack(spacing: PolkaSpace.md) {
                if let sign { tile(sign) }
                Text(title).polkaText(PolkaType.label).foregroundStyle(ink).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                PolkaIcon(.right, size: PolkaMeasure.iconSmall).foregroundStyle(ink)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: PolkaSize.control, alignment: .leading)
            .padding(.horizontal, PolkaSpace.sm)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
    }

    private func tile(_ sign: Sign) -> some View {
        sign.drawn(PolkaMeasure.moreIcon)
        .foregroundStyle(ink)
        .frame(width: PolkaMeasure.moreIconTile, height: PolkaMeasure.moreIconTile)
        .background(PolkaColor.surface3, in: Circle())
        .accessibilityHidden(true)
    }
}
