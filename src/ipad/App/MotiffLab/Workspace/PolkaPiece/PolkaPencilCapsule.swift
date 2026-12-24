import SwiftUI

/// The pencil's capsule in the top bar while its lens is on (kit rules, «Лист на пюпитре»; canvas B-17): on
/// `surface-3`, «Карандаш», its tools, one on at a time (on: `paper` in an `edge` frame): the phrases' boundary (a
/// touch of the notes sets a boundary, of a boundary takes it away, a drag moves it) and the musician's own finger
/// digits (canvas B-93: a touch of a note, then a digit of the row in the strip's place, PolkaFingersRow); «Отменить»,
/// which takes back the last edit of the phrases, and «Готово», which puts the pencil away. Tools the app has not got are not shown. Each
/// tool is drawn 44×40 in a touch target of 44. In a narrow window the word «Карандаш» gives way first (its name
/// stays the capsule's for VoiceOver), then the room between the tools and round «Готово» (a third of the screen), so the
/// capsule keeps to the title's room with its targets whole; «Готово» is never cut (E-shelf26-11).
struct PolkaPencilCapsule: View {
    let text: UIText
    /// The tool that is on, and another chosen.
    let chosen: PolkaPencilTool
    let choose: (PolkaPencilTool) -> Void
    let canUndo: Bool
    let undo: () -> Void
    let done: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            capsule(named: true)
            capsule(named: false)
            capsule(named: false, tight: true)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["polkaPiece.pencil"])
        .accessibilityIdentifier("ml-pencil-capsule")
    }

    /// One of its forms, for the body and for the test of the narrowest.
    func capsule(named: Bool, tight: Bool = false) -> some View {
        HStack(spacing: tight ? 0 : PolkaSpace.xs) {
            if named {
                Text(text["polkaPiece.pencil"]).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).lineLimit(1)
                    .fixedSize()
                    .padding(.horizontal, PolkaSpace.sm)
                    .accessibilityHidden(true)
            }
            tool(.phrase, text["polkaPiece.pencil.tool"], hint: text["polkaPiece.pencil.tool.hint"], selected: chosen == .boundary) {
                choose(.boundary)
            }
            tool(.hand, text["polkaPiece.fingers.tool"], hint: text["polkaPiece.fingers.tool.detail"], selected: chosen == .fingers) {
                choose(.fingers)
            }
            .accessibilityIdentifier("ml-pencil-fingers")
            tool(.undo, text["polkaPiece.pencil.undo"], selected: false, action: undo)
                .polkaUnavailable(canUndo ? nil : text["polkaPiece.pencil.nothingToUndo"])
            Button(text["polkaPiece.pencil.done"], action: done)
                .buttonStyle(.polka(.text, place: .panel, sides: tight ? PolkaSpace.xs : PolkaSpace.lg))
                .lineLimit(1)
                // A text larger than the bar has room for is as large as fits.
                .minimumScaleFactor(tight ? PolkaBar.leastScale : 1)
                .accessibilityLabel(text["polkaPiece.pencil.done.spoken"])
                .accessibilityIdentifier("ml-pencil-done")
        }
        .padding(.horizontal, tight ? PolkaSpace.xs : PolkaSpace.sm)
        .frame(height: PolkaSize.controlCompact)
        .background(PolkaColor.surface3, in: Capsule())
    }

    private func tool(_ icon: PolkaIconName, _ title: String, hint: String = "", selected: Bool, action: @escaping () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.sm)
        return Button(action: action) {
            PolkaIcon(icon, size: PolkaMeasure.iconLarge)
                .frame(width: PolkaSize.touchMin, height: PolkaMeasure.capsuleToolHeight)
                .background(selected ? PolkaColor.paper : Color.clear, in: shape)
                .overlay { if selected { shape.strokeBorder(PolkaColor.edge, lineWidth: PolkaMeasure.capsuleToolBorder) } }
                .frame(minHeight: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.sm))
        .accessibilityLabel(title)
        .accessibilityHint(hint)
        .help(hint.isEmpty ? title : hint)
        .polkaSelected(selected)
    }
}
