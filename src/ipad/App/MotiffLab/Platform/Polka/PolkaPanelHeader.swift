import SwiftUI

/// A panel's header (PolkaPanel; kit rules, «Компоненты и состояния»): on `paper`, 60 high, the icon of what it holds as an
/// outline (21.12: no black tile behind it; canvas B-147, B-148), the assistant's alone on a brass disc (`brassIcon`; B-24),
/// the title in `title-panel` and a close button of 44. No word of it is cut and no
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
            Button(action: close.perform) {
                PolkaIcon(.x, size: PolkaMeasure.iconLarge).frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaSize.touchMin / 2))
            .accessibilityLabel(close.title)
        }
        .padding(.leading, PolkaSpace.lg)
        .padding(.trailing, PolkaSpace.sm)
        .frame(minHeight: PolkaSize.panelHeader)
    }
}

/// The bar of a panel that is a window over the whole width (canvas NE-24), in the top bar's place and as high: the way back
/// by its word («К нотам») at its left, and the title in the middle of the rest. Its words keep whole as a panel's
/// header's do.
struct PolkaWindowHeader: View {
    let title: String
    var titleSpoken: String?
    let back: PolkaAction

    var body: some View {
        ViewThatFits(in: .horizontal) {
            bar(title)
            bar(title.polkaInTwo)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .foregroundStyle(PolkaColor.ink)
        .background(PolkaColor.paper)
        .overlay(alignment: .bottom) { PolkaRule(colour: PolkaColor.hair) }
        .polkaCatches()
    }

    private func bar(_ title: String) -> some View {
        HStack(spacing: PolkaSpace.sm) {
            Button(action: back.perform) {
                HStack(spacing: PolkaSpace.xxs) {
                    PolkaIcon(.left, size: PolkaMeasure.iconLarge).accessibilityHidden(true)
                    Text(back.title).polkaText(PolkaType.label).lineLimit(1)
                }
                .padding(.trailing, PolkaSpace.sm)
                .frame(minHeight: PolkaSize.touchMin)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
            .fixedSize()
            .accessibilityIdentifier("ml-panel-back")
            PolkaBarTitle(title: title, spoken: titleSpoken ?? self.title, style: PolkaType.titlePage)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
        .padding(.leading, PolkaSpace.sm)
        .padding(.trailing, PolkaSpace.md)
        .frame(minHeight: PolkaSize.topbar)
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
