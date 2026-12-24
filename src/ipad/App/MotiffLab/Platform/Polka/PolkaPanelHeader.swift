import SwiftUI

/// A panel's header (PolkaPanel; kit rules, «Компоненты и состояния»): on `paper`, 60 high, the icon, the title in
/// `title-panel`, the `accessory` («Выше или ниже» in portrait) and a close button of 44. No word of it is cut and no
/// target is made smaller where the panel is narrow, as in a third of the screen, or its text large (E-shelf26-11): first
/// the accessory's words go on two lines and the parts stand closer, then the title's, then the accessory goes under the
/// title; a word still wider than the panel is as large as fits. Its words grow to the first accessibility size, as the
/// shelf's (PolkaShelfMiddle): larger, they would leave the panel no room for what it holds (E-shelf26-12).
struct PolkaPanelHeader<Accessory: View>: View {
    let title: String
    /// The title as VoiceOver says it where it writes bars in numerals; nil: the title.
    let titleSpoken: String?
    let icon: PolkaIconName?
    let brassIcon: Bool
    let close: PolkaAction
    let accessory: (_ narrow: Bool) -> Accessory

    var body: some View {
        ViewThatFits(in: .horizontal) {
            bar(title, spacing: PolkaSpace.md) { accessory(false) }
            bar(title, spacing: PolkaSpace.sm) { accessory(true) }
            bar(title.polkaInTwo, spacing: PolkaSpace.sm) { accessory(true) }
            VStack(alignment: .leading, spacing: 0) {
                bar(title.polkaInTwo, spacing: PolkaSpace.sm) { EmptyView() }
                accessory(false)
                    .padding(.leading, PolkaSpace.lg)
                    .padding(.bottom, PolkaSpace.sm)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .background(PolkaColor.paper)
        .overlay(alignment: .bottom) { PolkaRule() }
    }

    private func bar<Part: View>(_ title: String, spacing: CGFloat, @ViewBuilder accessory: () -> Part) -> some View {
        HStack(spacing: spacing) {
            if let icon {
                PolkaIcon(icon, size: brassIcon ? PolkaMeasure.iconMedium : PolkaMeasure.iconLarge)
                    .frame(width: PolkaSize.panelIconTile, height: PolkaSize.panelIconTile)
                    .foregroundStyle(brassIcon ? PolkaColor.onBrass : PolkaColor.ink)
                    .background(brassIcon ? PolkaColor.brass : Color.clear, in: Circle())
            }
            Text(title).polkaText(PolkaType.titlePanel).foregroundStyle(PolkaColor.ink)
                .lineLimit(title.contains("\n") ? 2 : 1)
                .minimumScaleFactor(PolkaBar.leastScale)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel(titleSpoken ?? self.title)
                .accessibilityAddTraits(.isHeader)
            accessory()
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
