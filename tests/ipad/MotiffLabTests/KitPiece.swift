import Foundation
import XCTest

@testable import MotiffLab

/// The piece these tests were written against: the design kit's 97 generated bars of Für Elise
/// (tests/contracts/elise.musicxml), bundled with the tests. The app's own example is the whole piece
/// (OpenPiece.example, ScoreTests.testTheAppsExampleIsTheWholePiece).
enum KitPiece {
    private final class Marker {}

    static var example: (fileName: String, data: Data, title: String)? {
        guard let url = Bundle(for: Marker.self).url(forResource: "elise", withExtension: "musicxml"),
              let data = try? Data(contentsOf: url) else { return nil }
        return ("elise.musicxml", data, "Für Elise")
    }
}

extension KitPiece {
    /// The kit's piece open in music-core in English, with its sources read; its number is `opened`'s, for the test to
    /// close.
    @MainActor
    static func sources(opened: (Int32) -> Void) async throws -> SourcesController {
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        opened(piece.id)
        let sources = SourcesController()
        await sources.load(piece: piece.id, file: nil)
        return sources
    }
}

extension KitPiece {
    /// Where the first phrases of the kit's piece (and of the app's example) end as a musician marks them: nothing finds
    /// phrases (decision record 0043), so a test that needs a piece in phrases sets these.
    static let phraseEnds = [2880, 5760, 10560]

    /// Sets those phrases on an open piece as the musician does, a boundary each (`phrases.edit` "start").
    static func markPhrases(of piece: Int32) {
        for end in phraseEnds {
            _ = MusicCore.call(piece: piece, "phrases.edit", #"{"start": \#(end)}"#)
        }
    }

    /// A `phrases` answer as music-core writes one (contract 18) for phrases that touch and end at `ends`, in bars of four quarters
    /// from bar 1, none named or divided: for a rule of the app's that needs no piece.
    static func phrasesAnswer(ends: [Int]) -> String {
        var onset = 0
        let phrases = ends.enumerated().map { index, end -> String in
            defer { onset = end }
            return #"{"number": \#(index + 1), "name": null, "onset": \#(onset), "end": \#(end), "firstBar": \#(onset / 1920 + 1), "lastBar": \#((end - 1) / 1920 + 1), "#
                + #""bar": \#(onset / 1920 + 1), "beat": 1, "selectable": {"onset": \#(onset), "end": \#(end)}, "parts": [], "#
                + #""splitLetters": ["a", "b"]}"#
        }
        let spans = zip([0] + ends, ends).map { #"{"onset": \#($0), "end": \#($1)}"# }.joined(separator: ", ")
        let state = #"{"spans": [\#(spans)], "cuts": [], "names": [], "partNames": [], "remembered": null}"#
        return #"{"phrases": [\#(phrases.joined(separator: ", "))], "remembered": null, "state": \#(state), "sections": []}"#
    }
}
