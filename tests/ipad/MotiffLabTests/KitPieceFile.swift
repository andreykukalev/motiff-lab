import XCTest

@testable import MotiffLab

extension KitPiece {
    /// A project file of the kit's Für Elise in `folder`, titled `title`, with its id, as a build before 1.7 wrote it: the
    /// playlists in its `metadata` (and the ids it had before, when re-keyed).
    @discardableResult
    static func file(_ title: String, id: String, on playlists: [String] = [], formerIds: [String] = [], in folder: URL) throws -> URL {
        let example = try XCTUnwrap(KitPiece.example)
        let opened = facadeObject(MusicCore.open(fileName: example.fileName, data: example.data, request: #"{"id": "\#(id)"}"#))
        let number = try XCTUnwrap((opened?["piece"] as? NSNumber)?.int32Value)
        defer { MusicCore.close(piece: number) }
        let saved = MusicCore.call(piece: number, "project.save")
        var file = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(saved.utf8)) as? [String: Any])
        var workspace = try XCTUnwrap(file["workspace"] as? [String: Any])
        workspace["metadata"] = ["title": title, "playlists": playlists]
        file["workspace"] = workspace
        if !formerIds.isEmpty { file["formerIds"] = formerIds }
        let url = folder.appendingPathComponent("\(title).motiff.json")
        try JSONSerialization.data(withJSONObject: file).write(to: url)
        return url
    }
}
