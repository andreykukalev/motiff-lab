import SwiftUI

/// The pencil's capsule in the top bar while its lens is on (kit rules, «Лист на пюпитре»; canvas B-17): on
/// `surface-3`, «Карандаш», the one tool there is, the phrases' boundary (on: `paper` in an `edge` frame; a touch of
/// the notes sets a boundary, of a boundary takes it away, a drag moves it), «Отменить», which takes back the last
/// edit of the phrases, and «Готово», which puts the pencil away. Tools the app has not got are not shown. Each
/// tool is drawn 44×40 in a touch target of 44.
struct PolkaPencilCapsule: View {
    let text: UIText
    let canUndo: Bool
    let undo: () -> Void
    let done: () -> Void

    var body: some View {
        HStack(spacing: PolkaSpace.xs) {
            Text(text["polkaPiece.pencil"]).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).lineLimit(1)
                .padding(.horizontal, PolkaSpace.sm)
                .accessibilityAddTraits(.isHeader)
            tool(.phrase, text["polkaPiece.pencil.tool"], hint: text["polkaPiece.pencil.tool.hint"], selected: true) {}
            tool(.undo, text["polkaPiece.pencil.undo"], selected: false, action: undo)
                .polkaUnavailable(canUndo ? nil : text["polkaPiece.pencil.nothingToUndo"])
            Button(text["polkaPiece.pencil.done"], action: done)
                .buttonStyle(.polka(.text, place: .panel))
                .accessibilityLabel(text["polkaPiece.pencil.done.spoken"])
                .accessibilityIdentifier("ml-pencil-done")
        }
        .padding(.horizontal, PolkaSpace.sm)
        .frame(height: PolkaSize.controlCompact)
        .background(PolkaColor.surface3, in: Capsule())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-pencil-capsule")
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
        .buttonStyle(PolkaPressStyle(surface: .paper, cornerRadius: PolkaRadius.sm))
        .accessibilityLabel(title)
        .accessibilityHint(hint)
        .help(hint.isEmpty ? title : hint)
        .polkaSelected(selected)
    }
}
