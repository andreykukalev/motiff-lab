/// «Как в PDF» for notes read before the app kept their lines (canvas NE-31, #1349): the piece's own PDF read again on the
/// iPad, for its lines alone, while the piece stays open.
@MainActor
enum PaperLines {
    /// The piece's lines once those of its PDF were looked for: `source` is `ready`, or `unread` when the PDF does not tell
    /// them or they do not fit. Nil when nothing was learnt, and the piece is as it was: its PDF is not here, music-core did not
    /// answer, or `wanted` said no meanwhile.
    static func readAgain(_ piece: Int32, while wanted: () -> Bool) async -> LinesAnswer? {
        let reader = PdfReader()
        guard await reader.open(piece, beside: true) else { return nil }
        defer { reader.close() }
        while reader.pages.next != nil {
            guard wanted(), await reader.readNext() else { return nil }
        }
        let score = await reader.notes()?["musicXml"]
        guard wanted() else { return nil }
        return await PieceCore(piece: piece).readLines(score.map { ["musicXml": $0] } ?? [:]).value
    }
}
