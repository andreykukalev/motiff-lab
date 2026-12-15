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
