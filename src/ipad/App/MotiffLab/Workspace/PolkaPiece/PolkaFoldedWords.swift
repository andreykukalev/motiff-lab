import SwiftUI

/// What the app's words rest on, folded under its name: «Как посчитано», «На чём это основано».
struct PolkaFoldedWords: View {
    let title: String
    let words: String
    @Binding var open: Bool
    let text: UIText

    var body: some View {
        Button { open.toggle() } label: {
            HStack(spacing: PolkaSpace.xs) {
                PolkaIcon(open ? .down : .right, size: PolkaMeasure.lackingSign).accessibilityHidden(true)
                Text(title).polkaText(PolkaType.caption)
            }
            .foregroundStyle(PolkaColor.textMuted)
            .frame(minHeight: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.sm))
        .accessibilityValue(text[open ? "polkaPiece.structure.counted.open" : "polkaPiece.structure.counted.closed"])
        if open {
            Text(words).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.text2).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// What the musician said and the app counts with, by the pencil's sign («Ваша тональность», «ваш аккорд, 13.»): a touch changes it.
struct PolkaOwnChip: View {
    let title: String
    let change: () -> Void

    var body: some View {
        Button(action: change) {
            HStack(spacing: PolkaSize.basisTagGap) {
                PolkaIcon(.pencil, size: PolkaSize.basisTagIcon).accessibilityHidden(true)
                Text(title).polkaText(PolkaType.basisTag)
            }
            .foregroundStyle(PolkaColor.ink)
            .padding(.horizontal, PolkaSize.basisTagPaddingX)
            .frame(minHeight: PolkaSize.basisTagHeight)
            .overlay { Capsule().strokeBorder(PolkaColor.controlBorder, lineWidth: PolkaSize.basisTagBorder) }
            .frame(minHeight: PolkaSize.basisTagHit)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaSize.basisTagRadius))
    }
}
