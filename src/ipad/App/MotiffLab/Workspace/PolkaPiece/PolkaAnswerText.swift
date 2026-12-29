import SwiftUI

/// A paragraph of an answer: its words with their links (PolkaAnswerWords). A place or a fact with bars is shown in the
/// notes; the app's line about a term or a fact without them opens under the paragraph and closes at a second touch.
/// VoiceOver has the paragraph as one element, each link an action of it.
struct PolkaAnswerText: View {
    let words: PolkaAnswerWords
    let inlines: [AssistantAnswer.Inline]
    var style = PolkaType.body
    var colour = PolkaColor.ink
    /// Shows bars in the notes.
    let show: (BarSpan) -> Void
    /// The link whose line is open under the paragraph.
    @State private var opened: Int?

    private struct Link: Identifiable {
        let id: Int
        let name: String
    }

    private var links: [Link] {
        inlines.enumerated().compactMap { index, inline in
            guard let touch = words.touch(inline) else { return nil }
            let said = words.spoken([inline])
            guard case .show = touch else { return Link(id: index, name: words.text.format("polkaPiece.assistant.link.line", said)) }
            return Link(id: index, name: words.text.format("polkaPiece.assistant.link.show", said))
        }
    }

    private var line: String? {
        guard let opened, inlines.indices.contains(opened), case .line(let line)? = words.touch(inlines[opened]) else { return nil }
        return line
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            Text(words.shown(inlines, in: style)).polkaText(style).foregroundStyle(colour)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .environment(\.openURL, OpenURLAction { url in
                    if let index = PolkaAnswerWords.index(of: url) { touched(index) }
                    return .handled
                })
                .polkaListTouch(nil)
                .accessibilityRepresentation {
                    Text(words.spoken(inlines)).accessibilityActions {
                        ForEach(links) { link in Button(link.name) { touched(link.id) } }
                    }
                }
            if let line { PolkaInfoText(detail: line) }
        }
    }

    private func touched(_ index: Int) {
        guard inlines.indices.contains(index) else { return }
        switch words.touch(inlines[index]) {
        case .show(let place): show(place)
        case .line(let line):
            opened = opened == index ? nil : index
            if opened != nil { UIAccessibility.post(notification: .announcement, argument: line) }
        case nil: break
        }
    }
}

/// A comparison (canvas B-24b): the head over a rule, each row named at its start, what is written in bold beside what
/// would be. VoiceOver reads a row whole, each cell after the head it stands under.
struct PolkaAnswerTable: View {
    let table: AssistantAnswer.Table
    let words: PolkaAnswerWords
    let show: (BarSpan) -> Void

    /// The first column names the rows.
    private var named: Bool { table.columns.first?.isEmpty == true }

    var body: some View {
        VStack(spacing: 0) {
            row { column in
                Text(table.columns[column]).polkaText(PolkaType.sourceTag).foregroundStyle(PolkaColor.textMuted)
            }
            .accessibilityHidden(true)
            PolkaRule().padding(.leading, named ? PolkaMeasure.answerTableNames : 0)
            ForEach(Array(table.rows.enumerated()), id: \.offset) { _, cells in
                row { column in
                    if cells.indices.contains(column) { cell(cells[column], column) }
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel(said(cells))
                PolkaRule(colour: PolkaColor.hair)
            }
        }
    }

    private func row<Cell: View>(@ViewBuilder _ cell: @escaping (Int) -> Cell) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            ForEach(table.columns.indices, id: \.self) { column in
                let names = named && column == 0
                cell(column)
                    .padding(.vertical, PolkaSpace.sm)
                    .padding(.leading, names ? 0 : PolkaSpace.sm)
                    .frame(minWidth: names ? PolkaMeasure.answerTableNames : nil, maxWidth: names ? PolkaMeasure.answerTableNames : .infinity,
                           alignment: .leading)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func cell(_ inlines: [AssistantAnswer.Inline], _ column: Int) -> some View {
        let value = named ? column - 1 : column
        let style = value < 0 ? PolkaType.sourceTag : value == 0 ? PolkaType.lacking : PolkaType.cardKey
        return PolkaAnswerText(words: words, inlines: inlines, style: style, colour: value < 0 ? PolkaColor.textMuted : PolkaColor.ink, show: show)
    }

    private func said(_ cells: [[AssistantAnswer.Inline]]) -> String {
        zip(table.columns, cells).map { head, cell in
            [head, words.spoken(cell)].filter { !$0.isEmpty }.joined(separator: ": ")
        }.joined(separator: ". ")
    }
}

/// What a part of an answer, or a short answer, rests on (kit rules, «Три источника»): the app's facts in its colour with
/// the note's icon, the assistant's reading with its own, general knowledge muted with none. Words, not a button.
struct PolkaAnswerSource: View {
    let source: AssistantAnswer.Source
    let text: UIText

    var body: some View {
        HStack(spacing: PolkaSpace.xs) {
            if let icon { PolkaIcon(icon, size: PolkaMeasure.sourceIcon) }
            Text(shown).polkaText(PolkaType.sourceTag).lineLimit(1)
        }
        .foregroundStyle(colour)
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    private var shown: String {
        switch source {
        case .notes: text["polkaPiece.assistant.source.notes"]
        case .reading: text["polkaPiece.assistant.source.reading"]
        case .knowledge: text["polkaPiece.assistant.source.knowledge"]
        }
    }

    private var spoken: String {
        switch source {
        case .notes: text["polkaPiece.assistant.source.notes.spoken"]
        case .reading: text["polkaPiece.assistant.source.reading.spoken"]
        case .knowledge: text["polkaPiece.assistant.source.knowledge.spoken"]
        }
    }

    private var icon: PolkaIconName? {
        switch source {
        case .notes: .note
        case .reading: .ask
        case .knowledge: nil
        }
    }

    private var colour: Color {
        switch source {
        case .notes: PolkaColor.app
        case .reading: PolkaColor.sourceReading
        case .knowledge: PolkaColor.textMuted
        }
    }
}
