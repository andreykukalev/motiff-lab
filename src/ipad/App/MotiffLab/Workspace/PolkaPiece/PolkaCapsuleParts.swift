import SwiftUI

/// A button of a capsule in the top bar, the pencil's (PolkaPencilCapsule) or the sections' (PolkaSectionsCapsule): drawn 44×40 in a touch target of 44, on:
/// `paper` in an `edge` frame.
struct PolkaCapsuleButton: View {
    let icon: PolkaIconName
    let title: String
    var hint = ""
    var selected = false
    let action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.sm)
        Button(action: action) {
            PolkaIcon(icon, size: PolkaMeasure.iconLarge)
                .frame(width: PolkaSize.touchMin, height: PolkaMeasure.capsuleToolHeight)
                .background(selected ? PolkaColor.paper : Color.clear, in: shape)
                .overlay { if selected { shape.strokeBorder(PolkaColor.edge, lineWidth: PolkaMeasure.capsuleToolBorder) } }
                .frame(minHeight: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.sm))
        .accessibilityLabel(title)
        .help(hint.isEmpty ? title : hint)
        .polkaSelected(selected)
    }
}

/// «Отменить» and «Вернуть» of what a capsule is for.
struct PolkaCapsuleSteps: View {
    /// A step: whether there is one, and what takes it.
    struct Step {
        let can: Bool
        let act: () -> Void
    }

    let undo: Step
    let redo: Step
    let text: UIText

    var body: some View {
        PolkaCapsuleButton(icon: .undo, title: text["polkaPiece.pencil.undo"], action: undo.act)
            .polkaUnavailable(undo.can ? nil : text["polkaPiece.pencil.nothingToUndo"])
            .accessibilityIdentifier("ml-pencil-undo")
        PolkaCapsuleButton(icon: .redo, title: text["polkaPiece.pencil.redo"], action: redo.act)
            .polkaUnavailable(redo.can ? nil : text["polkaPiece.pencil.nothingToRedo"])
            .accessibilityIdentifier("ml-pencil-redo")
    }
}
