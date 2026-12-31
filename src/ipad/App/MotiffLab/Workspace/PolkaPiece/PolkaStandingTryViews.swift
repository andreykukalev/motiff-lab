import SwiftUI

// What says outside the notes that a try stands in the piece: over the sheet for VoiceOver, in the list of drafts, and where the app's own reading
// of what is written has no place (brief 4.10.24; canvas B-34, B-38; #1148). What stands is PolkaStandingTries'.

/// The plates in the notes as VoiceOver has them, over the bar each starts in: a button that opens the draft and one that puts back what is written.
/// Built by PolkaPieceNotes among the notes' elements.
struct PolkaStandingTryElements: View {
    let drafts: PolkaDrafts
    @ObservedObject var standing: PolkaStandingTries
    let text: UIText
    /// The bar in view that holds a tick; nil while it is out of view.
    let bar: @MainActor (Double) -> PolkaPieceNotes.SpokenBar?

    var body: some View {
        ForEach(standing.tries, id: \.onset) { one in
            if let bar = bar(one.ticks.lowerBound) {
                // Right of the phrase's, its part's and the place's elements.
                element(standing.opens(one), over: bar, right: PolkaSpace.xs) { drafts.show(one) }
                element(text["polkaTry.back"], over: bar, right: PolkaSpace.sm) { standing.takeOut(one) }
            }
        }
    }

    private func element(_ said: String, over bar: PolkaPieceNotes.SpokenBar, right: CGFloat, action: @escaping () -> Void) -> some View {
        let side = PolkaSize.touchMin
        return Color.clear
            .frame(width: side, height: side)
            .offset(x: bar.frame.minX + 2 * side + right, y: bar.frame.minY - side)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(said)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default, action)
    }
}

extension PolkaColor {
    /// «в пьесе» and «стоит проба» on the panels: `trial` on the light ones, whose green the dark ones leave too little to read, so there they are `ink`.
    static let trialWords = Color(polka: PolkaColorPair(light: PolkaPalette.trial.light, dark: PolkaPalette.ink.dark))
}

/// Under a draft in «Черновики пьесы» (B-34): «в пьесе», the name of its try that stands there, and the way back to what is written.
struct PolkaStandingTryRow: View {
    let standing: PolkaStandingTries
    let one: PolkaStandingTries.Try
    /// The bars it stands in.
    let bars: BarSpan?
    let text: UIText

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        HStack(spacing: 0) {
            HStack(spacing: PolkaSpace.sm) {
                PolkaIcon(.insert, size: PolkaMeasure.iconMedium).foregroundStyle(PolkaColor.trial)
                Text(text["polkaTry.here"]).polkaText(PolkaType.labelSm).foregroundStyle(PolkaColor.trialWords).fixedSize()
                Text(one.name ?? text.format("polkaDraft.try", String(one.number))).polkaText(PolkaType.handMark).foregroundStyle(PolkaColor.ink).lineLimit(1)
            }
            .padding(.leading, PolkaSpace.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(text.format("polkaTry.stands.which", standing.words(one)))
            Button { standing.takeOut(one) } label: {
                PolkaIcon(.undo, size: PolkaMeasure.iconMedium).foregroundStyle(PolkaColor.page)
                    .frame(width: PolkaToolMeasure.tryOut)
                    .frame(maxHeight: .infinity)
                    .background(PolkaColor.trial)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: 0))
            .accessibilityLabel([text["polkaTry.back"], bars?.words(text)].compactMap { $0 }.joined(separator: ", "))
            .accessibilityIdentifier("ml-draft-take-out")
        }
        .frame(minHeight: PolkaToolMeasure.tryIn)
        .fixedSize(horizontal: false, vertical: true)
        .background(PolkaColor.trialTint)
        .clipShape(shape)
        .overlay { shape.strokeBorder(PolkaColor.trial, lineWidth: PolkaToolMeasure.tryLine).allowsHitTesting(false) }
        .padding([.horizontal, .bottom], PolkaSpace.md)
    }
}

/// In place of the app's chords and fingers of what is written: «На месте стоит ваша проба», with the way back.
struct PolkaTryStandsLine: View {
    let standing: PolkaStandingTries
    let one: PolkaStandingTries.Try
    let text: UIText

    var body: some View {
        PolkaMissingLine(words: text["polkaTry.inPlace"], action: PolkaAction(title: text["polkaTry.back"]) { standing.takeOut(one) })
            .accessibilityIdentifier("ml-try-stands")
    }
}
