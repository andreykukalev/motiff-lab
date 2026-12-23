import SwiftUI

/// Words with a metronome mark's note in the music face at their own size (canvas C-01, B-12: «ля минор · 3/8 · ♩ = 72»):
/// the one way the piece's tempo stands among words, on the piece's top line, the library's card and the speed's heading.
/// The mark itself is written by `TempoReading.mark`.
enum PolkaTempoMark {
    static func line(_ words: String, _ style: PolkaTextStyle) -> AttributedString {
        // Built piece by piece, so no index of a string being restyled is ever used again.
        // A dotted note's dot is no sign of its own: it stays in the words' face.
        let notes = Set(CountedNote.allCases.map(\.sign)).filter { $0.count == 1 }
        var shown = AttributedString()
        for sign in words {
            var piece = AttributedString(String(sign))
            if notes.contains(String(sign)) { piece.font = style.music.font }
            shown.append(piece)
        }
        return shown
    }
}
