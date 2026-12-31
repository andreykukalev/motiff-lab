import SwiftUI

/// «Ещё» at the top bar's end (canvas B-102), on the notes' screen and the recording's: the button and what it opens
/// under it, which gets the way to close it. In a third of the screen the piece's sources come first in it (PolkaSourceNow).
struct PolkaMoreButton<Content: View>: View {
    /// What VoiceOver calls the button.
    let name: String
    /// Something in it is on that the screen says nowhere else.
    var lit = false
    @ViewBuilder let content: (_ close: @escaping () -> Void) -> Content
    @State private var open = false
    @Environment(\.polkaSourceInMore) private var source

    var body: some View {
        Button {
            PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
            open = true
        } label: {
            PolkaIcon(.more, size: PolkaMeasure.iconLarge).frame(width: PolkaSize.control, height: PolkaSize.control)
                .polkaBarLit(lit)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.lg))
        .accessibilityLabel(name)
        .help(name)
        .polkaPopover(isPresented: $open) {
            if let source {
                VStack(alignment: .leading, spacing: PolkaSpace.lg) {
                    PolkaSourceNow(materials: source.materials, ask: source.ask) { open = false }
                    content { open = false }
                }
            } else {
                content { open = false }
            }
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
/// them, in a narrow window one under the other; `foot`, the account and «Настройки», under both: each under its column
/// (AC-01), in a narrow window the account above «Настройки».
struct PolkaMoreGroups<Piece: View, Reading: View>: View {
    /// Nil where the settings cannot be shown over the piece.
    let foot: PolkaMoreFoot?
    @ViewBuilder let piece: Piece
    @ViewBuilder let reading: Reading
    @Environment(\.polkaPopoverWidth) private var room

    private static var wide: CGFloat { PolkaMeasure.morePieceWidth + 2 * PolkaSpace.sm + PolkaSize.lineWidth + PolkaSize.panelWidth }

    var body: some View {
        if (room ?? 0) >= Self.wide {
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                columns { piece } right: { reading }
                if let foot { columns { foot.account } right: { foot.settings } }
            }
            .frame(width: Self.wide)
        } else {
            VStack(alignment: .leading, spacing: PolkaSpace.lg) {
                group { piece }
                group {
                    reading
                    if let foot {
                        foot.account
                        foot.settings
                    }
                }
            }
            .frame(width: min(PolkaSize.panelWidth, room ?? .infinity))
        }
    }

    /// Two groups side by side, the rule between them.
    private func columns<Left: View, Right: View>(@ViewBuilder _ left: () -> Left, @ViewBuilder right: () -> Right) -> some View {
        HStack(alignment: .top, spacing: PolkaSpace.sm) {
            group(left).frame(width: PolkaMeasure.morePieceWidth)
            group(right).frame(width: PolkaSize.panelWidth)
                .padding(.leading, PolkaSpace.sm + PolkaSize.lineWidth)
                .overlay(alignment: .leading) {
                    Rectangle().fill(PolkaColor.hair).frame(width: PolkaSize.lineWidth).accessibilityHidden(true)
                }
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
    var spoken: String?
    let sign: PolkaMoreItem.Sign
    let close: () -> Void
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            PolkaRule()
            PolkaMoreItem(title: title, spoken: spoken, sign: sign, close: close, action: action)
        }
    }
}

/// «•••» at a list's row (canvas B-132, NT-06): what can be done with what the row is of, one item under another.
struct PolkaRowMenu<Items: View>: View {
    /// What the button does, «Переименовать, удалить», and of what, for VoiceOver.
    let name: String
    let of: String
    var iconSize = PolkaMeasure.iconMedium
    var target = PolkaSize.touchMin
    @ViewBuilder let items: (_ close: @escaping () -> Void) -> Items
    @State private var open = false

    var body: some View {
        Button { open = true } label: {
            PolkaIcon(.more, size: iconSize).frame(width: target, height: target)
        }
        .buttonStyle(PolkaPressStyle())
        .accessibilityLabel([name, of].joined(separator: ". "))
        .help(name)
        .polkaPopover(isPresented: $open) {
            VStack(alignment: .leading, spacing: 0) { items { open = false } }
                .frame(minWidth: PolkaMeasure.conversationMenu)
                .fixedSize(horizontal: true, vertical: false)
        }
    }
}

/// A row of «Ещё» that closes it and opens what it names, its name alone and an arrow at its end (B-102), on the notes' screen and the
/// recording's; in «Ещё» with its sign in a round `surface-3` tile at its start (B-102; answer 5 of 18.12), a kit icon
/// or, where the kit has none, the canvas's sign. While it cannot act (`polkaUnavailable` round it) its name, arrow and
/// sign are `nodata` (kit rules, «Недоступное»).
struct PolkaMoreItem: View {
    /// The sign at a row's start: a kit icon, the canvas's where the kit has none, or a person's photo or initials (AC-02).
    enum Sign {
        case icon(PolkaIconName)
        case canvas(PolkaSignName)
        case person(photo: String?, name: String)

        /// It drawn `size` wide and high, in the colour of the words round it.
        @ViewBuilder func drawn(_ size: CGFloat) -> some View {
            switch self {
            case .icon(let name): PolkaIcon(name, size: size)
            case .canvas(let name): PolkaSign(name, size: CGSize(width: size, height: size))
            case .person(let photo, let name): PolkaProfilePhoto(photo: photo, name: name, size: size)
            }
        }

        /// Whether it is its round tile itself.
        var isRound: Bool {
            if case .person = self { true } else { false }
        }
    }

    let title: String
    /// A line under it (canvas B-33).
    var detail: String?
    /// What VoiceOver says of it where that is more than its name.
    var spoken: String?
    var sign: Sign?
    /// It takes something away («Удалить разговор», B-132): its words and sign in `danger`.
    var danger = false
    /// Said in the place of the arrow: why it cannot act («нужны ноты», IN-46; `polkaUnavailable` round it makes it pale), or how
    /// what it is of stands («открыт», «3:02», SP-06).
    var ending: String?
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
                VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                    Text(title).polkaText(PolkaType.label).foregroundStyle(ink)
                    if let detail { Text(detail).polkaText(PolkaType.caption).foregroundStyle(enabled ? PolkaColor.textMuted : PolkaColor.nodata) }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if let ending {
                    Text(ending).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).accessibilityHidden(true)
                } else {
                    PolkaIcon(.right, size: PolkaMeasure.iconSmall).foregroundStyle(ink)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, minHeight: PolkaSize.control, alignment: .leading)
            .padding(.horizontal, PolkaSpace.sm)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
        .accessibilityLabel(spoken ?? [title, detail].compactMap { $0 }.joined(separator: ", "))
    }

    private func tile(_ sign: Sign) -> some View {
        sign.drawn(sign.isRound ? PolkaMeasure.moreIconTile : PolkaMeasure.moreIcon)
        .foregroundStyle(ink)
        .frame(width: PolkaMeasure.moreIconTile, height: PolkaMeasure.moreIconTile)
        .background(PolkaColor.surface3, in: Circle())
        .accessibilityHidden(true)
    }
}
