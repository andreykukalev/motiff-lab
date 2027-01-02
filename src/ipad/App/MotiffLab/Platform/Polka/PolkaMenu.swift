import SwiftUI

// A small menu or list at its control, in place of the system's: one look whatever it stands over (Andrei, 31 December).

extension View {
    /// A menu `width` wide at this control: a popover over the screen (`polkaPopover`), or, where the control stands in a popover,
    /// over that one, which stays open (`polkaListHost`; canvas SP-02, NE-31). A touch outside closes the menu alone.
    func polkaMenu<Menu: View>(isPresented: Binding<Bool>, width: CGFloat = PolkaMeasure.listWidth, @ViewBuilder menu: @escaping () -> Menu) -> some View {
        modifier(PolkaMenuAtControl(open: isPresented, width: width, menu: menu))
    }

    /// The heading of a popover: a menu opened from it is a white card under the whole of it, to its end (canvas SP-02).
    func polkaMenuCard() -> some View {
        transformAnchorPreference(key: PolkaListKey.self, value: .bounds) { item, heading in
            item?.source = heading
            item?.card = true
        }
    }
}

private struct PolkaMenuAtControl<Menu: View>: ViewModifier {
    @Binding var open: Bool
    let width: CGFloat
    @ViewBuilder let menu: () -> Menu
    /// The popover the control stands in; nil on the screen.
    @Environment(\.polkaPopoverWidth) private var inPopover

    func body(content: Content) -> some View {
        if inPopover == nil {
            content.polkaPopover(isPresented: $open) { menu().modifier(PolkaMenuWidth(width: width)) }
        } else {
            content
                .anchorPreference(key: PolkaListKey.self, value: .bounds) { source in
                    open ? PolkaListItem(source: source, width: width, close: { open = false }, content: AnyView(menu())) : nil
                }
                .preference(key: PolkaListOpenKey.self, value: open)
        }
    }
}

/// As wide as it is asked with the popover's own padding, as a menu over a popover is, and no wider than the window.
private struct PolkaMenuWidth: ViewModifier {
    let width: CGFloat
    @Environment(\.polkaPopoverWidth) private var room

    func body(content: Content) -> some View { content.frame(width: min(width - 2 * PolkaSpace.sm, room ?? width)) }
}

/// The values of a list as its rows; the one chosen closes it.
struct PolkaMenuChoices<Value: Hashable>: View {
    let options: [PolkaOption<Value>]
    @Binding var selection: Value
    @Binding var open: Bool

    var body: some View {
        PolkaList(options: options.map { PolkaListOption(value: $0.value, title: $0.title, detail: $0.detail, spoken: $0.spoken) }, selection: selection) { value in
            open = false
            selection = value
        }
    }
}
