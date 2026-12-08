import SwiftUI

/// A tap outside an open popover only closes it, as on iPadOS (the lead's decision 6 of v1.17, E-popover-1): each popover
/// of the strips (`stripPopover`) says it is open and how to close it (`OpenPopovers`), and `Strips` lays `PopoverShield`
/// over the room while one is. The cause it removes: SwiftUI hands a touch outside its popover on to the view under it, and
/// where that is a UIKit view (the score's and the roll's web views, a PDF's pages) the touch never reached SwiftUI, so the
/// popover stayed open and the notes took the tap as their own: the playhead moved or a bar was selected (the walk's run
/// 47931147621, PR #964). Not here: the strips themselves (another item of a bar acts, as on iPadOS's bars), the system's
/// menus (`Menu`), the cards at a mark, and the pencil palette, whose first touch outside acts on purpose (#543 8).
struct OpenPopovers: Equatable {
    /// How to close each popover open now, by the control it hangs from.
    private var closers: [UUID: () -> Void] = [:]

    init() {}

    /// The popover of one control, open: `close` sets its `isPresented` false.
    init(_ control: UUID, close: @escaping () -> Void) {
        closers = [control: close]
    }

    /// Whether a popover is open: the room is shielded.
    var any: Bool { !closers.isEmpty }

    /// Closes every popover open. Changes their controls' `isPresented`.
    func closeAll() {
        closers.values.forEach { $0() }
    }

    /// The popovers open in `other` too.
    mutating func merge(_ other: OpenPopovers) {
        closers.merge(other.closers) { kept, _ in kept }
    }

    /// The same controls' popovers open: a popover closed and another opened in the same update is a change.
    static func == (lhs: OpenPopovers, rhs: OpenPopovers) -> Bool {
        Set(lhs.closers.keys) == Set(rhs.closers.keys)
    }
}

/// The popovers open under a view, gathered from its controls (`SaysPopoverOpen`).
struct OpenPopoversKey: PreferenceKey {
    static var defaultValue: OpenPopovers { OpenPopovers() }

    static func reduce(value: inout OpenPopovers, nextValue: () -> OpenPopovers) {
        value.merge(nextValue())
    }
}

/// On a control with a popover (`stripPopover`): while it is open, it says so and how to close it (`OpenPopoversKey`).
struct SaysPopoverOpen: ViewModifier {
    let isPresented: Binding<Bool>
    @State private var control = UUID()

    func body(content: Content) -> some View {
        let binding = isPresented
        let open = binding.wrappedValue ? OpenPopovers(control, close: { binding.wrappedValue = false }) : OpenPopovers()
        return content.preference(key: OpenPopoversKey.self, value: open)
    }
}

/// Over the room while a popover is open (E-popover-1): the first touch there, a tap, the start of a drag or a pinch, a
/// finger or the Pencil, closes the popovers and goes no further, so the notes, the pages, the roll and a sheet beside it
/// never hear it; once they are closed it goes, and the next touch is theirs. As `TypingShield` puts the keyboard away.
struct PopoverShield: View {
    let popovers: OpenPopovers

    var body: some View {
        if popovers.any {
            Color.clear
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { _ in popovers.closeAll() })
                .accessibilityHidden(true)
        }
    }
}
