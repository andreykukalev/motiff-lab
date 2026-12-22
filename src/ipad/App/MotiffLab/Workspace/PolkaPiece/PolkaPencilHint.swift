import SwiftUI

/// The pencil's first-open line (canvas B-01; brief 4.3.9; kit rules of 22.12, Andrei's answer 7): «фразы ставят
/// карандашом» in the musician's hand, with an arrow to the pencil in the top bar over it and its ×. It shows over the
/// notes' top right corner under the pencil, at most once for a piece and only while the musician has no own boundary
/// in any piece; after the first one, or after its ×, it never shows again in any piece (`ViewStates.pencilHintOver`).
/// Taking the pencil puts it away for this piece (`PolkaPiecePhrases.offerPencilHint`, `endPencilHint`).
struct PolkaPencilHint: View {
    let text: UIText
    let close: () -> Void

    /// Whether the line shows as a piece opens: its phrases are read and there are none, it has not shown for the
    /// piece before (`seen`), and it is not over for every piece (`over`).
    static func shows(phrases: PiecePhrases?, seen: Bool, over: Bool) -> Bool {
        guard let phrases, !over else { return false }
        return phrases.units.isEmpty && !seen
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        VStack(alignment: .trailing, spacing: 0) {
            PolkaHintArrow()
                .stroke(PolkaColor.pencil, style: StrokeStyle(lineWidth: PolkaMeasure.controlBorderWidth, lineCap: .round, lineJoin: .round))
                .frame(width: PolkaSize.control, height: PolkaSpace.lg)
                .accessibilityHidden(true)
            HStack(spacing: 0) {
                Text(text["polkaPiece.pencil.hint"]).polkaText(PolkaType.handMark).foregroundStyle(PolkaColor.pencil)
                    .fixedSize(horizontal: false, vertical: true)
                Button(action: close) {
                    PolkaIcon(.x, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.ink)
                        .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                }
                .buttonStyle(PolkaPressStyle(cornerRadius: PolkaSize.touchMin / 2))
                .accessibilityLabel(text["polkaPiece.pencil.hint.close"])
            }
            .padding(.leading, PolkaSpace.md)
            .background(PolkaColor.paper, in: shape)
            .overlay { shape.strokeBorder(PolkaColor.hair, lineWidth: PolkaSize.lineWidth) }
        }
        // Its right edge the pencil's: «Ещё» and the bar's own margin stand to the right of that (PolkaPieceTopBar).
        .padding(.trailing, PolkaSpace.sm + PolkaSize.touchMin + PolkaSpace.xs)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-pencil-hint")
    }
}

/// The line over the notes while the piece's phrases show it (`PolkaPiecePhrases.pencilHint`, observed here); its ×
/// ends it for every piece.
struct PolkaPencilHintOverNotes: View {
    @ObservedObject var phrases: PolkaPiecePhrases
    let text: UIText

    var body: some View {
        if phrases.pencilHint {
            PolkaPencilHint(text: text) { phrases.endPencilHint() }
        }
    }
}

/// The line's arrow: from the foot of its frame's left up to the top of its middle, where the pencil is, with a head.
struct PolkaHintArrow: Shape {
    func path(in rect: CGRect) -> Path {
        let tip = CGPoint(x: rect.midX, y: rect.minY)
        let head = PolkaSpace.xs
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addQuadCurve(to: tip, control: CGPoint(x: rect.midX, y: rect.maxY))
        path.move(to: CGPoint(x: tip.x - head, y: tip.y + head))
        path.addLine(to: tip)
        path.addLine(to: CGPoint(x: tip.x + head, y: tip.y + head))
        return path
    }
}
