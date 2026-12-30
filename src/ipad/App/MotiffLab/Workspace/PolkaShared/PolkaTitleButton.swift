import SwiftUI

/// What opens under the piece's title in the top bar: other pieces to play now (canvas SP-01). The library's root puts it over the
/// piece's screens (`EnvironmentValues.polkaPieceList`), which know nothing of the library; without it the title is words alone.
@MainActor
final class PolkaPieceList {
    let text: UIText
    /// The list, with what closes it.
    let content: @MainActor (_ close: @escaping () -> Void) -> AnyView

    init(text: UIText, content: @escaping @MainActor (_ close: @escaping () -> Void) -> AnyView) {
        self.text = text
        self.content = content
    }
}

private struct PolkaPieceListKey: EnvironmentKey {
    static let defaultValue: PolkaPieceList? = nil
}

extension EnvironmentValues {
    var polkaPieceList: PolkaPieceList? {
        get { self[PolkaPieceListKey.self] }
        set { self[PolkaPieceListKey.self] = newValue }
    }
}

/// The piece's title and composer as a button (kit rules, «Верхняя строка», 30.12; canvas SP-01, SP-06): a small grey arrow at their
/// right, the same whatever is on the stack; while its list is open it stands on `band` in an `edge` frame, the arrow turned up.
/// The words stand where they would without the arrow (`centred`: as much room is kept before them); a long title is cut and the arrow is not.
struct PolkaTitleButton<Words: View>: View {
    let list: PolkaPieceList
    /// The title, the composer and what stands with them, for VoiceOver.
    let spoken: String
    let centred: Bool
    @ViewBuilder let words: Words
    @State private var open = false

    var body: some View {
        Button {
            PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
            open = true
        } label: {
            HStack(spacing: PolkaSpace.xs) {
                if centred { Color.clear.frame(width: PolkaBarMeasure.titleArrow, height: 0) }
                words
                PolkaIcon(open ? .up : .down, size: PolkaBarMeasure.titleArrow).foregroundStyle(PolkaColor.textMuted)
            }
            .padding(.horizontal, PolkaSpace.sm)
            .frame(minHeight: PolkaSize.control)
            .background {
                if open {
                    let shape = RoundedRectangle(cornerRadius: PolkaBarMeasure.titleRadius)
                    shape.fill(PolkaColor.band).overlay { shape.strokeBorder(PolkaColor.edge, lineWidth: PolkaMeasure.selectedBorder) }
                }
            }
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaBarMeasure.titleRadius))
        .accessibilityLabel(list.text.format("polkaPiece.title.other", spoken))
        .accessibilityValue(list.text[open ? "polkaPiece.title.open" : "polkaPiece.title.closed"])
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("ml-piece-title")
        .polkaPopover(isPresented: $open) { list.content { open = false } }
    }
}
