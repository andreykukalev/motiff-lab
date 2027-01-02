import SwiftUI

/// A step or × of a panel at the foot (PolkaFootPanel), the pencil's (PolkaPencilTools) or the sections' (PolkaWholeFoot): its sign alone, 48×48 (canvas PS-05).
struct PolkaCapsuleButton: View {
    let icon: PolkaIconName
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            PolkaIcon(icon, size: PolkaMeasure.iconLarge).frame(width: PolkaSize.control, height: PolkaSize.control)
        }
        .buttonStyle(PolkaFaceStyle(quiet: true))
        .accessibilityLabel(title)
        .help(title)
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
