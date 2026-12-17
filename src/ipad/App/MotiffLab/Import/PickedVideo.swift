import CoreTransferable
import Foundation
import UniformTypeIdentifiers

/// A video the musician picked in the system's picker of «Фото» (2.0 stage 2; brief 4.1.13; canvas B-152): the app
/// asks for no access to the library and gets this one video as a file, which the system takes away again as soon as
/// it is handed over. So it is copied (on the iPad's disk a copy shares the video's bytes until one of them changes)
/// into a folder of its own under the temporary folder, read there for its sound and removed with the folder as «Звук
/// из видео» closes (`VideoSoundSession.close`). The video in «Фото» is never changed.
struct PickedVideo: Transferable {
    /// The copy, and the folder made for it, which whoever takes the video removes.
    let url: URL
    var folder: URL { url.deletingLastPathComponent() }

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .movie) { received in
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent("video-\(UUID().uuidString)", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let copy = folder.appendingPathComponent(received.file.lastPathComponent)
            do {
                try FileManager.default.copyItem(at: received.file, to: copy)
            } catch {
                try? FileManager.default.removeItem(at: folder)
                throw error
            }
            return PickedVideo(url: copy)
        }
    }
}
