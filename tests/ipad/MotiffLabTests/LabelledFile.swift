import XCTest
@testable import MotiffLab

/// The kit's piece with labels of приёмы put on bars of it, a day apart from 14 December, as a project file.
enum LabelledFile {
    /// Written at `url`; answers the piece, left open in music-core for the test to close.
    static func make(_ labels: [(onset: Int, end: Int, name: String)], at url: URL) throws -> Int32 {
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let opened = try XCTUnwrap(facadeObject(MusicCore.open(fileName: example.fileName, data: example.data)))
        let piece = Int32(opened["piece"] as? Int ?? 0)
        XCTAssertGreaterThan(piece, 0, "\(opened)")
        for (day, label) in labels.enumerated() {
            let request = facadeRequest([
                "add": ["place": ["onset": label.onset, "end": label.end], "name": label.name],
                "now": "2026-12-\(14 + day)T09:00:00Z",
            ])
            XCTAssertNil(facadeObject(MusicCore.call(piece: piece, "labels.edit", request))?["error"])
        }
        try Data(MusicCore.call(piece: piece, "project.save").utf8).write(to: url)
        return piece
    }
}
