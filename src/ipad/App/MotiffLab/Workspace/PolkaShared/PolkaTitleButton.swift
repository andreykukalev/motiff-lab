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
/// The title stands where it would without the arrow (`centred`: as much room is kept before it); a long one is cut and the arrow is not.
/// In a `narrow` bar the arrow is in the title's line alone and keeps no room before it, so what stands under the title has the whole width (E-toprow-18).
struct PolkaTitleButton<Title: View, Under: View>: View {
    let list: PolkaPieceList
    /// The title, the composer and what stands with them, for VoiceOver.
    let spoken: String
    let centred: Bool
    let narrow: Bool
    /// Between the title and what stands under it.
    let gap: CGFloat
    @ViewBuilder let title: Title
    @ViewBuilder let under: Under
    @State private var open = false

    var body: some View {
        Button {
            PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
            open = true
        } label: {
            Group {
                if narrow {
                    lines { HStack(spacing: PolkaSpace.xs) { title; arrow } }
                } else {
                    HStack(spacing: PolkaSpace.xs) {
                        if centred { Color.clear.frame(width: PolkaBarMeasure.titleArrow, height: 0) }
                        lines { title }
                        arrow
                    }
                }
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

    private var arrow: some View {
        PolkaIcon(open ? .up : .down, size: PolkaBarMeasure.titleArrow).foregroundStyle(PolkaColor.textMuted)
    }

    private func lines<First: View>(@ViewBuilder _ first: () -> First) -> some View {
        VStack(alignment: centred ? .center : .leading, spacing: gap) {
            first()
            under
        }
    }
}
