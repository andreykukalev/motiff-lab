import AVFoundation
import Foundation
import UniformTypeIdentifiers

/// A recording that comes into the library from outside the app's own pickers (2.0 stage 2; brief 4.1.13, 4.13.2, 6.5;
/// canvas B-149, B-150): a file another app shares or «Файлы» opens with Motiff Lab, the sound taken from a video, a
/// file picked for a recording whose sound is not on this iPad. Only what the file is, whether the iPad may read it
/// and how its sound gets to a piece open in music-core; what the musician is asked and told is the intake's dialogs'
/// (Workspace/PolkaIntake). Nothing leaves the iPad here, and the musician's own file is only read.
enum RecordingIntake {
    /// What a file holds for the library: a sound, or a video whose sound can be taken.
    enum Kind: Equatable, Sendable {
        case sound, video
    }

    /// Why a file gave no recording (brief 6.5; canvas B-150; Andrei's answer 4 of 16 December).
    enum Refusal: Error, Equatable, Sendable {
        /// Protected from copying (a bought track, a track by subscription): the iPad does not let another app read it.
        case protected
        /// A video with no sound in it.
        case noSound
        /// The iPad could not read the sound.
        case unreadable
        /// The iPad has not the free space the sound needs.
        case noSpace
    }

    /// The extensions of files that are always protected, whatever the file says of itself: a track bought in the
    /// iTunes Store before 2009 or loaded from Apple Music.
    static let protectedExtensions: Set<String> = ["m4p"]

    /// Whether the file's name alone says that it is protected.
    static func isProtectedByName(_ url: URL) -> Bool {
        protectedExtensions.contains(url.pathExtension.lowercased())
    }

    /// What the file is by its name's extension; nil for one that is neither a sound nor a video (the caller reads it as
    /// a sound and says that it has none).
    static func kind(of url: URL) -> Kind? {
        guard let type = UTType(filenameExtension: url.pathExtension.lowercased()) else { return nil }
        if type.conforms(to: .audio) { return .sound }
        if type.conforms(to: .movie) || type.conforms(to: .video) { return .video }
        return nil
    }

    /// Whether the iPad says the file is protected from copying: by its extension, else as AVFoundation reads it, inside
    /// the file's security scope (a file picked in «Файлы»). A file it cannot read at all is not known to be protected.
    static func isProtected(_ url: URL) async -> Bool {
        if isProtectedByName(url) { return true }
        let lent = url.startAccessingSecurityScopedResource()
        defer { if lent { url.stopAccessingSecurityScopedResource() } }
        return (try? await AVURLAsset(url: url).load(.hasProtectedContent)) ?? false
    }

    /// A sound's file as a recording the iPad can take: how long it is, in whole milliseconds, or why it is refused.
    /// Read inside the file's security scope; nothing is written.
    static func check(_ url: URL) async -> Result<Int, Refusal> {
        let lent = url.startAccessingSecurityScopedResource()
        defer { if lent { url.stopAccessingSecurityScopedResource() } }
        if await isProtected(url) { return .failure(.protected) }
        let milliseconds = await Task.detached(priority: .userInitiated) { OriginalSounds.milliseconds(of: url) }.value
        guard let milliseconds, milliseconds > 0 else { return .failure(.unreadable) }
        return .success(milliseconds)
    }

    /// A recording added to a piece: its original's id, and whether the piece's file was written with it.
    struct Added: Equatable {
        let original: String
        let saved: Bool
    }

    /// The recording added to the piece open in music-core as one more original whose sound this iPad keeps, as
    /// Sources adds one (`OriginalSounds.add`: a sound that could not be kept leaves no original), and the piece's file
    /// written. Never on a second copy of the piece: the caller opens it first. A file that could not be written now
    /// leaves the recording in the open piece, whose screen writes the file again as it goes (`saved` false).
    static func add(_ sound: URL, to piece: OpenPiece, now: String) async -> Result<Added, RecordingPiece.Failure> {
        guard let project = piece.own?.id, let file = piece.file else { return .failure(.unopened(nil)) }
        switch await OriginalSounds.add(sound, to: piece.id, project: project, now: now) {
        case .failure(.refused(let answer)):
            return .failure(.unopened(facadeObject(answer)?["message"] as? String))
        case .failure(.notKept):
            return .failure(.soundNotKept)
        case .success(let added):
            let saved = (try? await ProjectFiles.save(piece: piece.id, to: file)) != nil
            return .success(Added(original: added.id, saved: saved))
        }
    }

    /// The sound of a recording this iPad has no copy of (the piece came from online, where a sound never goes, ADR
    /// 0030), brought back from a file the musician picks: copied as THAT original's sound, so the piece keeps its one
    /// recording with its segments and marks, and no second piece is made (lane C's question 13). Nil when it is kept.
    static func restore(_ sound: URL, project: String, original: String, in root: URL = OriginalSounds.root) async -> Refusal? {
        if case .failure(let refusal) = await check(sound) { return refusal }
        let kept = await Task.detached(priority: .userInitiated) {
            OriginalSounds.keep(sound, project: project, original: original, in: root)
        }.value
        if kept { return nil }
        return lacksSpace(for: size(of: sound)) ? .noSpace : .unreadable
    }

    // MARK: - The iPad's room

    /// A file's size in bytes, read inside its security scope; 0 when it cannot be seen.
    static func size(of url: URL) -> Int64 {
        let lent = url.startAccessingSecurityScopedResource()
        defer { if lent { url.stopAccessingSecurityScopedResource() } }
        return Int64((try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
    }

    /// Whether the iPad has less free space than `bytes` where the app keeps its files; false when it cannot tell.
    static func lacksSpace(for bytes: Int64, at folder: URL = FileManager.default.temporaryDirectory) -> Bool {
        guard let free = try? folder.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]).volumeAvailableCapacityForImportantUsage else {
            return false
        }
        return free < bytes
    }

    // MARK: - The copy iPadOS leaves

    /// The app's Documents, where iPadOS puts a file another app shares with it (`Documents/Inbox`).
    static var documents: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    /// Whether the file is a copy iPadOS made for the app in its `Documents/Inbox` (a file shared from another app),
    /// not the musician's own file opened where it lies.
    static func isInboxCopy(_ url: URL, documents: URL = documents) -> Bool {
        let inbox = documents.appendingPathComponent("Inbox", isDirectory: true).resolvingSymlinksInPath().path + "/"
        return url.resolvingSymlinksInPath().path.hasPrefix(inbox)
    }

    /// Every copy in the app's Inbox removed but those `kept` (the files a dialog is about): what iPadOS left there of
    /// a file the app was stopped before it took or gave up.
    static func clearInbox(keeping kept: Set<URL>, documents: URL = documents) {
        let inbox = documents.appendingPathComponent("Inbox", isDirectory: true)
        let keep = Set(kept.map { $0.resolvingSymlinksInPath().path })
        let files = (try? FileManager.default.contentsOfDirectory(at: inbox, includingPropertiesForKeys: nil)) ?? []
        for file in files where !keep.contains(file.resolvingSymlinksInPath().path) {
            try? FileManager.default.removeItem(at: file)
        }
    }

    /// The file is done with, taken or refused: a copy iPadOS made for the app is removed, so nothing is left behind
    /// in the app's Documents; the musician's own file stays as it is.
    static func finished(with url: URL, documents: URL = documents) {
        if isInboxCopy(url, documents: documents) { try? FileManager.default.removeItem(at: url) }
    }
}
