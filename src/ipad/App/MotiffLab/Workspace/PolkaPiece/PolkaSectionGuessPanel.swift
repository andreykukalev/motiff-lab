import SwiftUI

/// «Вариант приложения» of the piece's sections (canvas VP-10…VP-12; brief 4.7.8): what the app takes them to be and what that rests on; with no sections of the
/// musician's own each of them to take or all, beside theirs only where it parts from them. It says «Похоже» and takes nothing by itself.
struct PolkaSectionGuessPanel: View {
    let session: PolkaPieceSession
    let layout: PolkaPiecePanelLayout
    @Binding var panel: PolkaPieceScreen.Panel?
    @ObservedObject var structure: PolkaStructure

    private var text: UIText { session.text }

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.sections.guess"], icon: .spark, text: text, close: { panel = nil }) {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                if let guess = structure.guess {
                    card(guess)
                    if guess.differences.isEmpty {
                        rows(guess.sections)
                        PolkaFlow(spacing: PolkaSpace.sm, lineSpacing: PolkaSpace.sm) {
                            Button(text["polkaPiece.sections.guess.takeAll"], action: takeAll).buttonStyle(.polka(.normal, place: .panel)).accessibilityIdentifier("ml-guess-take-all")
                            away
                        }
                    } else {
                        legend
                        differences(guess.differences)
                        away
                    }
                }
            }
        }
        // Nothing of it is left to take: how the piece is built, with the musician's sections.
        .onChange(of: structure.guess == nil) { _, none in if none { panel = .structure } }
    }

    private var away: some View {
        Button(text["polkaPiece.sections.guess.away"]) { panel = nil }.buttonStyle(.polka(.normal, place: .panel)).accessibilityIdentifier("ml-guess-away")
    }

    private func card(_ guess: SectionGuessAnswer) -> some View {
        PolkaStripeCard(ground: .assumed) {
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                PolkaCardTitle(title: text["polkaPiece.sections.guess.title"], ground: .assumed)
                Text(guess.headline).polkaText(PolkaType.lead).foregroundStyle(PolkaColor.ink).fixedSize(horizontal: false, vertical: true)
                if guess.differences.isEmpty {
                    ForEach(guess.grounds, id: \.text) { ground in
                        HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.sm) {
                            Text(verbatim: "•").accessibilityHidden(true)
                            Text(ground.text).fixedSize(horizontal: false, vertical: true).accessibilityLabel(ground.spoken)
                        }
                        .polkaText(PolkaType.caption)
                        .foregroundStyle(PolkaColor.text2)
                    }
                }
            }
            .padding(PolkaSpace.lg)
        }
    }

    private func rows(_ sections: [SectionGuessAnswer.Section]) -> some View {
        list(sections, id: \.onset) { section in
            HStack(spacing: PolkaSpace.md) {
                PolkaGuessLetter(letter: section.letter)
                Text(section.address).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                Spacer(minLength: 0)
                Button(text["polkaPiece.sections.guess.take"]) { structure.take(section) }.buttonStyle(.polka(.text, place: .panel, sides: PolkaSpace.sm))
                    .accessibilityLabel(text.format("polkaPiece.sections.guess.take.spoken", section.letter, section.addressSpoken))
            }
        }
    }

    /// Whose brackets are whose.
    private var legend: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            PolkaWholeLegendLine(words: text["polkaPiece.sections.legend.own"]) { PolkaWholeBracket().stroke(PolkaColor.pencil, style: PolkaWholeBracket.line).frame(height: PolkaSpace.xs) }
            PolkaWholeLegendLine(words: text["polkaPiece.sections.legend.guess"]) {
                PolkaWholeBracket(under: true).stroke(PolkaColor.app, style: StrokeStyle(lineWidth: PolkaMeasure.wholeGuessLine, dash: PolkaSize.guessDash)).frame(height: PolkaSpace.xs)
            }
        }
    }

    private func differences(_ differences: [SectionGuessAnswer.Difference]) -> some View {
        list(differences, id: \.onset) { difference in
            HStack(spacing: PolkaSpace.md) {
                VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                    HStack(spacing: PolkaSpace.sm) {
                        if let was = difference.wasAt {
                            Text(was).polkaText(PolkaType.handMark.sized(PolkaMeasure.phraseName)).foregroundStyle(PolkaColor.pencil)
                            PolkaIcon(.right, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.textMuted)
                        }
                        Text(difference.at).polkaText(PolkaType.lead).foregroundStyle(PolkaColor.app)
                    }
                    Text(difference.text).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.text2).fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(difference.spoken)
                Spacer(minLength: 0)
                Button(text.format("polkaPiece.sections.guess.takeAt", difference.at)) { structure.take(difference) }.buttonStyle(.polka(.normal, place: .panel))
                    .accessibilityLabel(text.format("polkaPiece.sections.guess.take.spoken", difference.letter, difference.addressSpoken))
            }
        }
    }

    /// A card of rows, a line between two.
    private func list<Item, ID: Hashable, Row: View>(_ items: [Item], id: KeyPath<Item, ID>, @ViewBuilder row: @escaping (Item) -> Row) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.lg)
        return VStack(spacing: 0) {
            ForEach(items, id: id) { item in
                row(item).padding(.horizontal, PolkaSpace.lg).padding(.vertical, PolkaSpace.xs)
                    .frame(maxWidth: .infinity, minHeight: PolkaSize.control)
                    .overlay(alignment: .bottom) { if item[keyPath: id] != items.last?[keyPath: id] { PolkaRule() } }
            }
        }
        .background(PolkaColor.paper, in: shape)
        .overlay { shape.strokeBorder(PolkaColor.line, lineWidth: PolkaSize.lineWidth) }
    }

    private func takeAll() {
        structure.takeAll {
            panel = .structure
            session.show(PolkaSessionNotice(text: text["polkaPiece.sections.guess.taken"], offer: .undoSections))
        }
    }
}

/// The letter the app gives a section, dashed.
private struct PolkaGuessLetter: View {
    let letter: String

    var body: some View {
        Text(letter).polkaText(PolkaType.label).foregroundStyle(PolkaColor.app)
            .frame(minWidth: PolkaMeasure.wholeGuessLetter, minHeight: PolkaMeasure.wholeGuessLetter)
            .overlay {
                RoundedRectangle(cornerRadius: PolkaRadius.sm)
                    .strokeBorder(PolkaColor.app, style: StrokeStyle(lineWidth: PolkaMeasure.controlBorderWidth, dash: PolkaSize.guessDash.map { $0 / 2 }))
            }
            .accessibilityHidden(true)
    }
}
