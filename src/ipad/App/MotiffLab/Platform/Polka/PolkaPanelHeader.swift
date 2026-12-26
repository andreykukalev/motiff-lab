import SwiftUI

/// A panel's header (PolkaPanel; kit rules, «Компоненты и состояния»): on `paper`, 60 high, the icon of what it holds as an
/// outline (21.12: no black tile behind it; canvas B-147, B-148), the assistant's alone on a brass disc (`brassIcon`; B-24),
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
    var brassIcon = false
    let close: PolkaAction

    var body: some View {
        ViewThatFits(in: .horizontal) {
            bar(title, spacing: PolkaSpace.md)
            bar(title, spacing: PolkaSpace.sm)
            bar(title.polkaInTwo, spacing: PolkaSpace.sm)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .background(PolkaColor.paper)
        .overlay(alignment: .bottom) { PolkaRule() }
        .polkaCatches()
    }

    private func bar(_ title: String, spacing: CGFloat) -> some View {
        HStack(spacing: spacing) {
            if let icon {
                PolkaIcon(icon, size: brassIcon ? PolkaMeasure.iconMedium : PolkaMeasure.iconLarge)
                    .frame(width: PolkaSize.panelIconTile, height: PolkaSize.panelIconTile)
                    .foregroundStyle(brassIcon ? PolkaColor.onBrass : PolkaColor.ink)
                    .background(brassIcon ? PolkaColor.brass : Color.clear, in: Circle())
            }
            PolkaBarTitle(title: title, spoken: titleSpoken ?? self.title, style: PolkaType.titlePanel)
                .frame(maxWidth: .infinity, alignment: .leading)
            PolkaCloseButton(title: close.title, close: close.perform)
        }
        .padding(.leading, PolkaSpace.lg)
        .padding(.trailing, PolkaSpace.sm)
        .frame(minHeight: PolkaSize.panelHeader)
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

/// The bar of a panel that is a window over the whole width (IN-47): the way `back` at its left, its title in the middle of the
/// window, and the ×. Its words keep whole as a panel's header's do: where the title does not fit in the middle, it stands in the
/// room beside the way back, then on two lines there.
struct PolkaPanelWindowBar: View {
    let title: String
    var titleSpoken: String?
    var back: PolkaPanelBack?
    let close: PolkaAction

    var body: some View {
        PolkaWindowBar(close: close) {
            if let back {
                ViewThatFits(in: .horizontal) {
                    beside(back, title, inMiddle: true)
                    beside(back, title)
                    beside(back, title.polkaInTwo)
                }
            } else {
                ViewThatFits(in: .horizontal) {
                    words(title)
                    words(title.polkaInTwo)
                }
                .padding(.leading, Self.closing)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    /// What the × takes at the right, so as much stands free at the left of a title in the middle.
    private static let closing = PolkaSize.control + PolkaSpace.sm

    private func beside(_ back: PolkaPanelBack, _ title: String, inMiddle: Bool = false) -> some View {
        HStack(spacing: PolkaSpace.sm) {
            PolkaPanelBackButton(back: back)
            words(title).frame(maxWidth: .infinity)
            if inMiddle { PolkaPanelBackButton(back: back).hidden().padding(.trailing, -Self.closing) }
        }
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

/// «‹» with the word where it leads (kit rules, «‹ Инструменты»): a panel's row under its header begins with it (PolkaPanelPlaceRow),
/// a window's bar at its left.
struct PolkaPanelBackButton: View {
    let back: PolkaPanelBack

    var body: some View {
        Button(action: back.perform) {
            HStack(spacing: PolkaSpace.xs) {
                PolkaIcon(.left, size: PolkaMeasure.iconSmall)
                Text(back.title).polkaText(PolkaType.label.sized(PolkaBarMeasure.back)).lineLimit(1)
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
