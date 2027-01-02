import SwiftUI

/// «•••» at a list's row or at a menu's heading (canvas B-132, NT-06, SP-02): what can be done with what the row is of, one item under
/// another (`PolkaMenuItem`), in a menu at the button (`polkaMenu`), over the menu the button stands in too. Open, it is on `on` as
/// everything open is (kit, rule 3; SP-02 draws `track`).
struct PolkaRowMenu<Items: View>: View {
    /// What the button does, «Переименовать, удалить», and of what, for VoiceOver.
    let name: String
    let of: String
    var iconSize = PolkaMeasure.iconMedium
    var target = PolkaSize.touchMin
    /// At a heading it is `textMuted` while its menu is closed (SP-02); at a row `ink` (B-132).
    var quiet = false
    @ViewBuilder let items: (_ close: @escaping () -> Void) -> Items
    @State private var open = false

    var body: some View {
        Button { open = true } label: {
            PolkaIcon(.more, size: iconSize).frame(width: target, height: target)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md, ink: quiet && !open ? PolkaColor.textMuted : PolkaColor.ink))
        .background(open ? PolkaColor.on : Color.clear, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
        .accessibilityLabel([name, of].joined(separator: ". "))
        .help(name)
        .polkaMenu(isPresented: $open, width: PolkaMeasure.menuWidth) {
            PolkaMenuItems { items { open = false } }
        }
    }
}

/// The items of a short menu, a `line` between each two (canvas B-132, SP-02): a `PolkaMenuItem`, or another row given `polkaMenuRow`.
struct PolkaMenuItems<Items: View>: View {
    @ViewBuilder let items: Items

    var body: some View {
        // Each row draws the line over itself; the first one's falls outside.
        VStack(alignment: .leading, spacing: PolkaSize.lineWidth) { items }.clipped()
    }
}

extension View {
    /// A row of a short menu: at least 54 high, its words and sign in from the edge, the line over it.
    func polkaMenuRow() -> some View {
        padding(.horizontal, PolkaMeasure.menuInset)
            .padding(.vertical, PolkaSpace.xs)
            .frame(maxWidth: .infinity, minHeight: PolkaMeasure.menuRow, alignment: .leading)
            .overlay(alignment: .top) { PolkaRule().offset(y: -PolkaSize.lineWidth).accessibilityHidden(true) }
    }
}

/// An item of a short menu (canvas B-132, SP-02): its sign without a tile and its words, no arrow; a touch closes the menu and does it.
/// While it cannot act (`polkaUnavailable` round it) both are `nodata`.
struct PolkaMenuItem: View {
    let title: String
    /// A line under it (canvas B-33).
    var detail: String?
    var sign: PolkaIconName?
    /// It takes something away («Удалить разговор», B-132): its words and sign in `danger`.
    var danger = false
    let close: () -> Void
    let action: () -> Void
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        Button {
            close()
            action()
        } label: {
            HStack(spacing: PolkaSpace.md) {
                if let sign { PolkaIcon(sign).foregroundStyle(ink(PolkaColor.text2)) }
                PolkaTitleAndDetail(title: title, detail: detail, enabled: enabled, danger: danger)
            }
            .polkaMenuRow()
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.sm))
        .accessibilityLabel([title, detail].compactMap { $0 }.joined(separator: ", "))
    }

    private func ink(_ colour: Color) -> Color { !enabled ? PolkaColor.nodata : danger ? PolkaColor.danger : colour }
}
