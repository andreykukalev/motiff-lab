import SwiftUI

/// «Строки PDF не прочитались» under the piece's title in its details (canvas B-61, #1349): the notes came from a paper whose
/// lines could not be read. Nothing for any other piece.
struct PolkaLibraryLinesUnread: View {
    let lines: LinesAnswer?
    let text: UIText

    var body: some View {
        if let lines, let title = Self.title(lines, text: text) {
            HStack(spacing: PolkaSpace.sm) {
                PolkaIcon(.info, size: PolkaMeasure.iconMedium).foregroundStyle(PolkaColor.ink)
                PolkaTitleAndDetail(title: title, detail: lines.choice == .usual ? text["polkaPiece.linesUnread.usual"] : nil, enabled: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, PolkaSpace.md)
            .padding(.vertical, PolkaSpace.sm)
            .frame(maxWidth: .infinity, minHeight: PolkaSize.touchMin, alignment: .leading)
            .background(PolkaColor.surface3, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("ml-lines-unread")
        }
    }

    /// The words, by what the notes were read from; nil while the lines are not known to be unread.
    static func title(_ lines: LinesAnswer, text: UIText) -> String? {
        guard lines.source == .unread else { return nil }
        return text[lines.from == .scan ? "polkaPiece.linesUnread.scan" : "polkaPiece.linesUnread.pdf"]
    }
}
