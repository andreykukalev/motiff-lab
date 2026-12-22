import AVFoundation
import Foundation

/// A recording's sound added to a piece as an original (version 0.6, decision record 0030; experiment «Новые источники»):
/// kept "device", beside the project file on this iPad only, never in the project file and never online. A copy of the
/// file the player picked is kept in Application Support, `OriginalSounds/<environment>/<project>/<original>.<extension>`
/// (not in Documents, so the Files app does not show it); the player's own file is only read, never changed or moved.
/// Its original is "here" for music-core when the copy is there (`sources.layers` with "here"), which makes it a view of
/// the switch («Исполнение»).
enum OriginalSounds {
    /// This environment's own place: each environment has its own library.
    static var root: URL { kept("OriginalSounds") }

    /// This environment's folder of one kind of sound kept on this iPad only, in Application Support (not in Documents,
    /// so the Files app does not show it): the originals' sounds here, the musician's takes (`TakesStore`).
    static func kept(_ kind: String) -> URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(kind, isDirectory: true)
            .appendingPathComponent(EnvironmentSetup.current().rawValue, isDirectory: true)
    }

    static func folder(project: String, in root: URL = root) -> URL {
        root.appendingPathComponent(safe(project), isDirectory: true)
    }

    /// The copy kept for the original, if there is one.
    static func file(project: String, original: String, in root: URL = root) -> URL? {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder(project: project, in: root), includingPropertiesForKeys: nil)) ?? []
        return files.first { $0.deletingPathExtension().lastPathComponent == safe(original) }
    }

    /// The ids of the originals whose sound is kept here for the project.
    static func ids(project: String, in root: URL = root) -> [String] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder(project: project, in: root), includingPropertiesForKeys: nil)) ?? []
        return files.map { $0.deletingPathExtension().lastPathComponent }.sorted()
    }

    /// Copies the player's file as the original's sound; false when it could not be read or written. The player's file is
    /// read once, inside its security scope, and left as it was.
    static func keep(_ picked: URL, project: String, original: String, in root: URL = root) -> Bool {
        let target = folder(project: project, in: root)
            .appendingPathComponent(safe(original))
            .appendingPathExtension(picked.pathExtension.isEmpty ? "m4a" : picked.pathExtension.lowercased())
        do {
            try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            if let earlier = file(project: project, original: original, in: root) { try FileManager.default.removeItem(at: earlier) }
            let lent = picked.startAccessingSecurityScopedResource()
            defer { if lent { picked.stopAccessingSecurityScopedResource() } }
            try FileManager.default.copyItem(at: picked, to: target)
            return true
        } catch {
            return false
        }
    }

    /// A recording added by `add`: its original's id and music-core's answer, the piece's sources as they are then.
    struct Added: Sendable {
        let id: String
        let answer: String
    }

    /// Why `add` added no recording: music-core refused the original (its answer, with its words), or the sound could
    /// not be kept here and the original was taken out again.
    enum AddFailure: Error, Equatable {
        case refused(answer: String)
        case notKept
    }

    /// The recording at `file` added to the piece open in music-core as one more original whose sound this iPad keeps
    /// (`sources.original.add`, kept "device", described off the main thread by `picked`) and its sound copied here
    /// (`keep`): the one way Sources, the intake and the walk's seed add one. A sound that could not be kept leaves no
    /// original behind (`sources.original.remove`). The piece's file is not written here: the caller saves it.
    /// E-intake-4 (docs/ui-edge-cases.md).
    static func add(_ file: URL, to piece: Int32, project: String, now: String, in root: URL = root) async -> Result<Added, AddFailure> {
        let described = await Task.detached(priority: .userInitiated) { Self.picked(file) }.value
        let adding = request(described.addition(now: now), project: project)
        let answer = await MusicCore.run { PieceCore(piece: piece).send(.sourcesOriginalAdd, adding) }
        guard let object = facadeObject(answer), object["error"] == nil, let id = object["id"] as? String else {
            return .failure(.refused(answer: answer))
        }
        let kept = await Task.detached(priority: .userInitiated) { Self.keep(file, project: project, original: id, in: root) }.value
        guard kept else {
            let removing = request(["id": id, "withNotes": false, "now": now], project: project)
            _ = await MusicCore.run { PieceCore(piece: piece).send(.sourcesOriginalRemove, removing) }
            return .failure(.notKept)
        }
        return .success(Added(id: id, answer: answer))
    }

    /// A recording the player picked, as music-core takes it to describe its original: its file's name, how long it is,
    /// and its bytes, which give music-core only the fingerprint (none for a very large file, described without it).
    struct Picked: Sendable {
        let fileName: String
        let milliseconds: Int?
        let data: Data?
    }

    /// The largest recording whose bytes are read for its fingerprint.
    static let fingerprintLimit = 200 * 1024 * 1024

    /// The picked file described, read inside its security scope: added to a piece in Sources, or as a new piece from Add
    /// piece (v1.1, finding 29).
    static func picked(_ url: URL) -> Picked {
        let lent = url.startAccessingSecurityScopedResource()
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        let data = size > 0 && size <= fingerprintLimit ? try? Data(contentsOf: url) : nil
        if lent { url.stopAccessingSecurityScopedResource() }
        return Picked(fileName: url.lastPathComponent, milliseconds: milliseconds(of: url), data: data)
    }

    /// A request of the calls that see the piece's sources as this iPad has them (`sources.layers`, the Sources
    /// sheet's operations): its fields, with this iPad as the device and, as "here", the originals of `project` whose
    /// sound it keeps (none for a piece with no project).
    static func request(_ fields: [String: Any] = [:], project: String?) -> String {
        var request = fields
        request["device"] = "ipad"
        request["here"] = project.map { ids(project: $0) } ?? []
        return facadeRequest(request)
    }

    /// How long a recording is, in whole milliseconds; nil when the iPad cannot read it.
    static func milliseconds(of url: URL) -> Int? {
        let lent = url.startAccessingSecurityScopedResource()
        defer { if lent { url.stopAccessingSecurityScopedResource() } }
        guard let file = try? AVAudioFile(forReading: url), file.processingFormat.sampleRate > 0 else { return nil }
        return Int((Double(file.length) / file.processingFormat.sampleRate * 1000).rounded())
    }

    /// Forgets the sounds of originals the piece no longer has live (deleted, or deleted elsewhere): their copies go from
    /// this iPad, as a deleted original's bytes leave the device (0030, section 4). Run when the piece opens, so an Undo
    /// in the session still finds the sound.
    static func forget(project: String, keeping live: Set<String>, in root: URL = root) {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder(project: project, in: root), includingPropertiesForKeys: nil)) ?? []
        for file in files where !live.contains(file.deletingPathExtension().lastPathComponent) {
            try? FileManager.default.removeItem(at: file)
        }
    }

    /// A name that is safe as one path component.
    static func safe(_ name: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_-"))
        let cleaned = String(name.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" })
        return cleaned.isEmpty ? "_" : cleaned
    }
}

extension OriginalSounds.Picked {
    /// The fields of `sources.original.add` for the recording added at `now`, its sound kept on this device.
    func addition(now: String) -> [String: Any] {
        var fields: [String: Any] = ["kind": "audio", "fileName": fileName, "kept": "device", "now": now]
        if let milliseconds { fields["durationMs"] = milliseconds }
        if let data { fields["data"] = data.base64EncodedString() }
        return fields
    }
}
