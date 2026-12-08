import SwiftUI

// The items of the pills and the shelf: an action as its icon alone or as its icon and its word, ‹ or ›, and the line
// between groups.

/// ‹ or › of a pill: the phrase's (`Pill`) or a draft's приём's (`DraftAssemblyPill`), its word for VoiceOver.
@MainActor func stepItem(_ icon: String, _ label: String, enabled: Bool = true, action: @escaping () -> Void) -> some View {
    Button(action: action) {
        Icon(name: icon).frame(width: 32, height: 32)
    }
    .buttonStyle(DSItemStyle())
    .disabled(!enabled)
    .accessibilityLabel(label)
}

/// The thin line between groups of a pill's or the shelf's items.
struct ItemDivider: View {
    var body: some View {
        Rectangle().fill(Color.ds("hairline")).frame(width: 1, height: 22).padding(.horizontal, 2)
    }
}

/// An action of the pill as its icon alone (#495 UX-11): the word for VoiceOver and the pointer's tip.
@MainActor func iconItem(_ icon: String, _ label: String, on: Bool, action: @escaping () -> Void) -> some View {
    Button(action: action) {
        Icon(name: icon)
    }
    .buttonStyle(DSIconItemStyle(on: on))
    .accessibilityLabel(label)
    .accessibilityAddTraits(on ? .isSelected : [])
    .help(label)
}

/// An action of the shelf as its icon and its word (ds.css `.pill .it`, v1.11, the lead's decision 6: the selection's
/// actions, read at the instrument; the PDF's metronome, E-shelf-7), the word on the kit's label type (`SteadyLabel`); at
/// the accessibility text sizes, where the shelf's type stops growing, a long press shows it large (E-shelf-6). `filled`:
/// the door to open next (v1.15, `DoorPath`).
@MainActor func wordItem(_ icon: String, _ label: String, on: Bool = false, filled: Bool = false, action: @escaping () -> Void) -> some View {
    Button(action: action) {
        HStack(spacing: CGFloat.ds("s-2")) {
            Icon(name: icon, size: CGFloat.ds("icon-s"))
            Text(label).lineLimit(1)
        }
    }
    .buttonStyle(DSItemStyle(on: on, filled: filled))
    .accessibilityAddTraits(on ? .isSelected : [])
    .accessibilityShowsLargeContentViewer()
}
