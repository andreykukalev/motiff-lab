import SwiftUI

/// «Тактов в строке» and «Такты» in «Ещё», «Как читать» (canvas NE-31; brief 4.2.7): the lines the piece is read on, from a
/// list, and how even its bars are, in a grid of their own: the longer name takes no room from the three words of «Размер»
/// (#1375). Nothing for a piece with no lines of its own to choose (one only shown over another).
struct PolkaLinesChoice: View {
    let session: PolkaPieceSession
    @ObservedObject var lines: PieceLinesModel
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if let answer = lines.answer {
            let text = session.text
            Grid(alignment: .leading, horizontalSpacing: PolkaSpace.md, verticalSpacing: 0) {
                PolkaRule()
                PolkaMoreChoice(name: text["polkaPiece.more.lines"], under: typeSize.isAccessibilitySize) {
                    PolkaListButton(name: text["polkaPiece.more.lines"], options: Self.options(answer, numbers: lines.numbers, text: text),
                                    selection: lines.chosen) { session.choose($0) }
                        .accessibilityIdentifier("ml-more-lines")
                }
                PolkaRule()
                PolkaMoreChoice(name: text["polkaPiece.more.bars"]) {
                    PolkaSegments(name: text["polkaPiece.more.bars"], options: [
                        PolkaOption(value: LinesAnswer.Spacing.even, title: text["polkaPiece.more.even"]),
                        PolkaOption(value: .dense, title: text["polkaPiece.more.dense"]),
                    ], selection: Binding(get: { answer.spacing ?? .even }, set: { session.choose($0) }))
                }
            }
        }
    }

    /// The list: «Как сейчас» for a piece read before 1.28, the paper's or the file's own lines where the notes have them,
    /// «Обычно», and the numbers, those the notes would run together on pale. While the notes are not measured yet only the
    /// number that stands is there.
    static func options(_ answer: LinesAnswer, numbers: [PieceLayout.Number], text: UIText) -> [PolkaListOption<LinesChoice>] {
        var options: [PolkaListOption<LinesChoice>] = []
        if answer.now {
            options.append(PolkaListOption(value: .now, title: text["polkaPiece.lines.now"], detail: text["polkaPiece.lines.now.more"]))
        }
        let paper = (answer.from ?? .pdf).rawValue
        // The iPad reads a PDF's lines again itself; a picture's it cannot.
        let readable = answer.source == .ready || (answer.source == .toRead && answer.from == .pdf)
        if readable {
            options.append(PolkaListOption(value: .source, title: text["polkaPiece.lines.\(paper)"], detail: text["polkaPiece.lines.\(paper).more"]))
        } else if answer.source == .unread {
            options.append(PolkaListOption(value: .source, title: text["polkaPiece.lines.\(paper)"], unavailable: text["polkaPiece.lines.\(paper).unread"]))
        }
        options.append(PolkaListOption(value: .usual, title: text["polkaPiece.lines.usual"], detail: answer.usual.map { usual(of: $0, text: text) }))
        let chosen: [PieceLayout.Number] = answer.barsInLine.map { [PieceLayout.Number(bars: $0, fits: true)] } ?? []
        options += (numbers.isEmpty ? chosen : numbers).map { number in
            PolkaListOption(value: .bars(number.bars), title: String(number.bars), unavailable: number.fits ? nil : text["polkaPiece.lines.tooMany"],
                            spoken: text.count("polkaPiece.barCount", number.bars))
        }
        return options
    }

    /// «6–7 тактов», or «6 тактов» where every line has as many.
    private static func usual(of bars: LinesAnswer.Bars, text: UIText) -> String {
        guard bars.least < bars.most else { return text.count("polkaPiece.barCount", bars.most) }
        return text.count("polkaPiece.lines.barsFrom", bars.most).replacingOccurrences(of: "{1}", with: String(bars.least))
    }
}
