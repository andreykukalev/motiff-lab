import SwiftUI
import XCTest

@testable import MotiffLab

/// The piece's tempo among words (S4 of the 1.22 screen check; canvas C-01, B-12): one metronome mark, «♩ = 72» with a
/// space each side of its sign, on the piece's top line and the library's card alike, its note in the music face at the
/// words' own size.
@MainActor
final class PolkaTempoMarkTests: XCTestCase {
    func off_testTheCardWritesTheMarkAsTheTopLineDoes() {
        XCTAssertEqual(TempoReading.mark(CountedNote.quarter.sign, "72"), "♩ = 72")
        XCTAssertEqual(TempoReading.mark(CountedNote.quarter.sign, "72", source: "inferred"), "♩ ≈ 72")
        XCTAssertEqual(TempoReading.mark(CountedNote.half.sign, "36", source: "assumed"), "𝅗𝅥 ?")
    }

    func off_testOnlyTheNoteIsInTheMusicFace() {
        let style = PolkaType.caption
        let shown = PolkaTempoMark.line("ля минор · 3/8 · ♩ = 72 · 𝅗𝅥 = 36", style)
        var music: [String] = []
        for run in shown.runs where run.font == style.music.font {
            music.append(String(shown[run.range].characters))
        }
        XCTAssertEqual(music, ["♩", "𝅗𝅥"])
        XCTAssertEqual(String(shown.characters), "ля минор · 3/8 · ♩ = 72 · 𝅗𝅥 = 36", "no word changed")
    }
}
