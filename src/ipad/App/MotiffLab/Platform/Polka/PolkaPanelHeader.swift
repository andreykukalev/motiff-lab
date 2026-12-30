import SwiftUI

/// A panel's header (PolkaPanel; kit rules, «Компоненты и состояния»): on `paper`, 60 high, the icon of what it holds as an
/// outline (21.12: no black tile behind it; canvas B-147, B-148), the assistant's alone on a brass disc (`card`; B-24),
/// the title in `title-panel` and the ×. No word of it is cut and no
/// target is made smaller where the panel is narrow or its text large (E-shelf26-11): first the parts stand closer, then
/// the title goes on two lines; a word still wider than the panel is as large as fits. Its words grow to the first
/// accessibility size, as the shelf's (PolkaShelfMiddle): larger, they would leave the panel no room for what it holds
/// (E-shelf26-12).
struct PolkaPanelHeader: View {
    let title: String
    /// The title as VoiceOver says it where it writes bars in numerals; nil: the title.
    var titleSpoken: String?
    let icon: PolkaIconName?
    var card: PolkaPanelCard?
    let close: PolkaAction

    var body: some View {
        ViewThatFits(in: .horizontal) {
            bar(title, spacing: PolkaSpace.md)
            bar(title, spacing: PolkaSpace.sm)
            bar(title.polkaInTwo, spacing: PolkaSpace.sm)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .background(PolkaColor.paper)
        .overlay(alignment: .bottom) { if card == nil { PolkaRule() } }
        .polkaCatches()
    }

    private func bar(_ title: String, spacing: CGFloat) -> some View {
        HStack(spacing: spacing) {
            PolkaPanelTitle(title: title, spoken: titleSpoken ?? self.title, icon: icon, card: card, spacing: spacing)
            PolkaCloseButton(title: close.title, close: close.perform)
        }
        .padding(.leading, PolkaSpace.lg)
        .padding(.trailing, PolkaSpace.sm)
        .frame(minHeight: PolkaSize.panelHeader)
    }
}

/// What a panel that stands as a card has besides (the assistant's; canvas B-24, NE-24): its icon on a brass disc, one more
/// button before the ×, and under both, with no rule between, the panel's own row.
struct PolkaPanelCard {
    /// The button before the ×; nil while there is nothing behind it.
    var more: More?

    struct More {
        let title: String
        let icon: PolkaIconName
        let id: String
        let perform: () -> Void
    }
}

/// A panel's icon and title at the start of its bar, with the card's own button at the end.
private struct PolkaPanelTitle: View {
    let title: String
    let spoken: String
    let icon: PolkaIconName?
    let card: PolkaPanelCard?
    let spacing: CGFloat

    var body: some View {
        HStack(spacing: spacing) {
            if let icon {
                PolkaIcon(icon, size: card == nil ? PolkaMeasure.iconLarge : PolkaMeasure.iconMedium)
                    .frame(width: PolkaSize.panelIconTile, height: PolkaSize.panelIconTile)
                    .foregroundStyle(card == nil ? PolkaColor.ink : PolkaColor.onBrass)
                    .background(card == nil ? Color.clear : PolkaColor.brass, in: Circle())
            }
            PolkaBarTitle(title: title, spoken: spoken, style: PolkaType.titlePanel)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let more = card?.more {
                Button(action: more.perform) {
                    PolkaIcon(more.icon, size: PolkaBarMeasure.icon).frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                }
                .buttonStyle(PolkaPressStyle(cornerRadius: PolkaSize.touchMin / 2))
                .accessibilityLabel(more.title)
                .help(more.title)
                .accessibilityIdentifier(more.id)
            }
        }
    }
}

/// The × of a panel, a window or a dialog, at its right (kit rules, «Верхняя строка», IN-03).
struct PolkaCloseButton: View {
    let title: String
    let close: () -> Void

    var body: some View {
        Button(action: close) {
            PolkaIcon(.x, size: PolkaBarMeasure.icon).frame(width: PolkaSize.control, height: PolkaSize.control)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaSize.control / 2))
        .accessibilityLabel(title)
        .help(title)
    }
}

/// The bar of a panel that is a window over the whole width (IN-47): its title in the middle of the window, and the ×. Its words
/// keep whole as a panel's header's do: where they do not fit one line, on two. A card's bar is its header, at the left (NE-24).
struct PolkaPanelWindowBar: View {
    let title: String
    var titleSpoken: String?
    var icon: PolkaIconName?
    var card: PolkaPanelCard?
    let close: PolkaAction

    var body: some View {
        PolkaWindowBar(height: PolkaBarMeasure.panelWindow, ruled: card == nil, close: close) {
            if card == nil {
                ViewThatFits(in: .horizontal) {
                    words(title)
                    words(title.polkaInTwo)
                }
                // As much free at the left as the × takes at the right.
                .padding(.leading, PolkaSize.control + PolkaSpace.sm)
            } else {
                PolkaPanelTitle(title: title, spoken: titleSpoken ?? title, icon: icon, card: card, spacing: PolkaSpace.sm)
                    .padding(.leading, PolkaSpace.sm)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func words(_ title: String) -> some View {
        PolkaBarTitle(title: title, spoken: titleSpoken ?? self.title, style: PolkaType.titlePage).multilineTextAlignment(.center)
    }
}

/// The way from a panel a step back, to the one it was opened from: its name, and what VoiceOver says of the way.
struct PolkaPanelBack {
    let title: String
    let spoken: String
    let perform: () -> Void
}

/// «‹» with the word where it leads (kit rules, «‹ Инструменты»): the row under a panel's header or a window's bar begins with
/// it (PolkaPanelPlaceRow).
struct PolkaPanelBackButton: View {
    let back: PolkaPanelBack

    var body: some View {
        Button(action: back.perform) {
            HStack(spacing: PolkaSpace.xs) {
                PolkaIcon(.left, size: PolkaMeasure.iconSmall)
                Text(back.title).polkaText(PolkaType.label.sized(PolkaBarMeasure.word)).lineLimit(1)
            }
            .fixedSize()
            .foregroundStyle(PolkaColor.ink)
            .padding(.trailing, PolkaSpace.sm)
            .frame(minHeight: PolkaSize.toolsBackRow)
        }
        .buttonStyle(PolkaPressStyle())
        .accessibilityLabel(back.spoken)
        .accessibilityIdentifier("ml-panel-back")
    }
}

/// The title in a panel's bar: whole on its line or two, as large as fits, a heading for VoiceOver.
private struct PolkaBarTitle: View {
    let title: String
    let spoken: String
    let style: PolkaTextStyle

    var body: some View {
        Text(title).polkaText(style).foregroundStyle(PolkaColor.ink)
            .lineLimit(title.contains("\n") ? 2 : 1)
            .minimumScaleFactor(PolkaBar.leastScale)
            .accessibilityLabel(spoken)
            .accessibilityAddTraits(.isHeader)
    }
}

/// What the bars over the screen's parts share (a panel's header, the pencil's capsule).
enum PolkaBar {
    /// How small a bar's word may be drawn, of its size, where even alone it is wider than the bar: whole, never cut.
    static let leastScale: CGFloat = 1 / 2
}

extension String {
    /// The words on two lines, parted at the space nearest their middle (of two as near, the later), so the view that shows them asks for the width of
    /// the wider line; one word stays as it is.
    var polkaInTwo: String {
        let spaces = enumerated().filter { $0.element == " " }.map(\.offset)
        // Twice the distance to the middle, so it stays a whole number.
        func away(_ space: Int) -> Int { abs(2 * space - (count - 1)) }
        guard let space = spaces.reversed().min(by: { away($0) < away($1) }) else { return self }
        return "\(prefix(space))\n\(dropFirst(space + 1))"
    }
}
