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
