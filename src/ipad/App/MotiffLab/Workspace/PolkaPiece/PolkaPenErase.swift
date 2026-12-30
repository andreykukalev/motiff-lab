import SwiftUI

/// «Стереть все рисунки на странице…» of the pencil's row (canvas B-73; behavior.md, 4.11.9), on the notes and on a PDF: asked first,
/// then told with «Вернуть»; a page with no drawings asks nothing and says so. What goes is the pen's strokes alone.
enum PolkaPenErase {
    /// What the question's sheet is, for what stays on it.
    enum Sheet: String { case notes, pdf }

    /// «… на странице 3», «… на страницах 3–4», by what is said (`erase`, `erased`, `nothingDrawn`).
    static func words(_ words: String, _ pages: ClosedRange<Int>, _ text: UIText) -> String {
        let number = pages.count == 1 ? "one" : "more"
        return text.format("polkaPiece.pencil.\(words).\(number)", String(pages.lowerBound), String(pages.upperBound))
    }

    /// What is told of the pages: their drawings are gone, or there were none.
    static func told(_ erased: Bool, _ pages: ClosedRange<Int>, _ text: UIText) -> PolkaSessionNotice {
        PolkaSessionNotice(text: words(erased ? "erased" : "nothingDrawn", pages, text), offer: erased ? .putDrawingsBack : nil)
    }

    /// The question.
    struct Question: View {
        let sheet: Sheet
        let pages: ClosedRange<Int>
        let text: UIText
        let erase: () -> Void
        let close: () -> Void

        var body: some View {
            let line = text["polkaPiece.pencil.erase.\(sheet.rawValue)"]
            PolkaDialog(title: PolkaPenErase.words("erase", pages, text), width: PolkaMeasure.dialogNarrowWidth, close: close) {
                EmptyView()
            } content: {
                Text(line).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink).fixedSize(horizontal: false, vertical: true)
            } footer: {
                PolkaDialogButtons {
                    Button(text["polkaPiece.pencil.erase.keep"], action: close).buttonStyle(.polka(.normal))
                    Button(text["polkaPiece.pencil.erase"]) {
                        close()
                        erase()
                    }
                    .buttonStyle(.polka(.danger))
                    .accessibilityIdentifier("ml-pencil-erase")
                }
            }
            .onAppear { UIAccessibility.post(notification: .announcement, argument: line) }
        }
    }
}

/// The same on the notes of a piece's screen.
extension PolkaPencil {
    /// The pages of the notes in view are to lose their drawings: `ask` opens the question. Shows drawings hidden in the notes, for the
    /// musician to see what they are asked of.
    func askErase(_ ask: @escaping (PolkaPieceDialog) -> Void) {
        guard score.pages.first > 0, session.piece.triesChange() else { return }
        let pages = score.pages.first...max(score.pages.first, score.pages.last)
        score.stylus.showDrawings()
        Task {
            if await score.penModel.strokes(on: pages).isEmpty { tell(false, pages) } else { ask(.erase(pages)) }
        }
    }

    func erase(_ pages: ClosedRange<Int>) {
        Task {
            if await score.penModel.erase(pages, in: session.piece.id) { tell(true, pages) }
        }
    }

    private func tell(_ erased: Bool, _ pages: ClosedRange<Int>) {
        session.show(PolkaPenErase.told(erased, pages, session.text))
    }
}
