import SwiftUI

/// Words with a metronome mark's note in the music face at their own size (canvas C-01, B-12: «ля минор · 3/8 · ♩ = 72»):
/// the one way the piece's tempo stands among words, on the piece's top line, the library's card and the speed's heading.
/// The mark itself is written by `TempoReading.mark`.
enum PolkaTempoMark {
    static func line(_ words: String, _ style: PolkaTextStyle) -> AttributedString {
        var shown = AttributedString(words)
        for note in [TempoReading.halfNote, TempoReading.quarterNote] {
            var from = shown.startIndex
            while from < shown.endIndex, let sign = shown[from...].range(of: note) {
                shown[sign].font = style.music.font
                from = sign.upperBound
            }
        }
        return shown
    }
}
