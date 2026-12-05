import SwiftUI

/// The mode in the bar (version 0.5; the approved mockup v0.5.2, #479 items 21 and 23; since v1.11, plan item 1, one
/// target in place of the three of the capsule): the chosen mode's icon and name (its icon alone where the bar is short,
/// the name for VoiceOver), tinted as the chosen one was, at the width of the longest name so nothing moves as the mode
/// changes. It opens the modes under it, Navigate, Select and Pen (Edit notes lives in the piano roll), each with what it
/// does, the chosen one tinted with a check, in the row of the switch of views' menu (`CheckedMenuRow`). H, S and P on a
/// keyboard choose with the menu closed, as before.
struct ModeButton: View {
    let chosen: InteractionMode
    let text: UIText
    /// The modes this view does not have (Select on a PDF's pages), listed and not chosen.
    var unavailable: Set<InteractionMode> = []
    /// Where the bar is short (TopBar, #582 item 2): the chosen mode by its icon alone, its name for VoiceOver.
    var compact = false
    let choose: (InteractionMode) -> Void
    @State private var open = false

    // E-bar-2.
    var body: some View {
        Button {
            open.toggle()
        } label: {
            HStack(spacing: CGFloat.ds("s-1")) {
                Icon(name: chosen.icon, size: CGFloat.ds("icon-l"))
                if !compact {
                    ZStack(alignment: .leading) {
                        // Every name, unseen, holds the longest one's width (SteadyWord's way).
                        ForEach(InteractionMode.inBar, id: \.self) { mode in
                            Text(text[mode.label]).dsType(.label).lineLimit(1).fixedSize().hidden()
                        }
                        Text(text[chosen.label]).dsType(.label).lineLimit(1).fixedSize()
                    }
                    Icon(name: "chevd", size: CGFloat.ds("icon-s"))
                }
            }
            .padding(.horizontal, compact ? 0 : CGFloat.ds("s-2"))
            .frame(minWidth: CGFloat.ds("h-control"), minHeight: CGFloat.ds("h-control"))
        }
        .buttonStyle(BarActionStyle(on: true))
        // The tint of the chosen mode is a capsule, never a square running past its ends (#582 item 3).
        .controlShape(.capsule)
        .accessibilityLabel(text["mode.label"])
        .accessibilityValue(text[chosen.label])
        .accessibilityHint(text[Self.hint(chosen)])
        .accessibilityIdentifier("ml-bar-mode")
        .background { keys }
        .stripPopover(isPresented: $open) {
            menu.presentationCompactAdaptation(.popover)
        }
    }

    /// The modes under the button: each its icon, name and what it does on the iPad; one this view does not have dimmed,
    /// with why.
    private var menu: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(InteractionMode.inBar, id: \.self) { mode in
                let available = !unavailable.contains(mode)
                CheckedMenuRow(icon: mode.icon, name: text[mode.label], detail: text[Self.detail(mode, available)], on: chosen == mode) {
                    open = false
                    if chosen != mode { choose(mode) }
                }
                .disabled(!available)
                .opacity(available ? 1 : 0.38)
                .accessibilityLabel(text[mode.label])
                .accessibilityHint(text[Self.detail(mode, available)])
                // The walk's way to the row (`Walk.chooseMode`), never the unseen key of the same name (`keys`).
                .accessibilityIdentifier("ml-mode-\(mode.rawValue)")
            }
        }
        .padding(CGFloat.ds("s-1"))
        .frame(width: ScoreScreen.popoverWidth)
    }

    /// H, S and P on a keyboard, with the menu closed (the way of `UndoKeys`): unseen buttons for each mode this view has.
    private var keys: some View {
        Group {
            ForEach(InteractionMode.inBar.filter { !unavailable.contains($0) }, id: \.self) { mode in
                Button(text[mode.label]) { choose(mode) }.keyboardShortcut(KeyEquivalent(mode.key), modifiers: [])
            }
        }
        .frame(width: 0, height: 0)
        .opacity(0)
        .accessibilityHidden(true)
    }

    /// What the mode does on the iPad, where the stylus follows the tool (#479 item 18); the web's hints speak of a mouse.
    private static func hint(_ mode: InteractionMode) -> String {
        "modePad.\(mode.rawValue)Hint"
    }

    /// The menu's line under a mode: what it does, or why this view does not have it.
    private static func detail(_ mode: InteractionMode, _ available: Bool) -> String {
        available ? hint(mode) : "modePad.pdfOnly"
    }
}

/// The score's modes in its bar: the Pen is the bar's Pen being on (`PenModel.penOn`).
struct ModeGroup: View {
    /// The bar's mode other than the Pen (`ScoreController.mode`).
    @Binding var mode: InteractionMode
    @ObservedObject var penModel: PenModel
    let text: UIText
    var compact = false

    var body: some View {
        ModeButton(chosen: penModel.penOn ? .pen : mode, text: text, compact: compact) { chosen in
            if chosen == .pen {
                if !penModel.penOn { penModel.pen.writeOnChoosing() }
                penModel.penOn = true
            } else {
                mode = chosen
                penModel.penOn = false
            }
        }
    }
}
