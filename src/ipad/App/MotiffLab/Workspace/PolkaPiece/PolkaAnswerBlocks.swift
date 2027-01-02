import SwiftUI

/// What an answer says under its point: its words, tables, the rows that sound and the places that lead to the notes.
struct PolkaAnswerBlocks: View {
    let session: PolkaPieceSession
    /// Names what sounds of its rows, with the row.
    let id: String
    let words: PolkaAnswerWords
    let blocks: [AssistantAnswer.Block]
    let show: (BarSpan) -> Void

    var body: some View {
        ForEach(Array(blocks.enumerated()), id: \.offset) { index, block in
            switch block {
            case .text(let inlines): PolkaAnswerText(words: words, inlines: inlines, show: show)
            case .table(let table): PolkaAnswerTable(table: table, words: words, show: show)
            case let .rows(rows, chords):
                PolkaAnswerRows(session: session, sound: session.tools.answersSound, id: "\(id).rows\(index)", rows: rows, chords: chords)
            case .places(let places): PolkaAnswerPlaces(session: session, places: places.compactMap(\.address))
            }
        }
    }
}
