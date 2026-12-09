import AVFoundation
import Foundation
import YouTubeKit

/// «По ссылке YouTube» in Add piece, only in Andrei's own builds (project.internal.yml, his request of 2026-12-09): he
/// tests recognition on many recordings and no longer exports each from YouTube by hand. This iPad reads the video's
/// streams (YouTubeKit: on the device first, the library author's server only when that fails, which learns the video's
/// id and nothing else), takes the sound alone and copies it into an .m4a file named by the video's title, and the file
/// becomes a recording piece as one picked in Files does (`RecordingPiece`); its notes are recognised in Sources as any
/// recording's. The file lies in a folder of its own under the temporary folder only until the piece has its copy. Players
/// never see this: the product takes only the player's own file (2026-10-31), and the App Store refuses a YouTube
/// download (App Review Guidelines 5.2.3).
enum YouTubeAudio {
    /// The way's words in Add piece (`AddPieceWay.youtube`), in Words/Internal.{en,ru}.json beside this file: the app's own
    /// word files, which tests/shared/i18n.test.mjs checks, carry nothing of a build for testing.
    static let titleKey = "youtube.title", lineKey = "youtube.line", detailKey = "youtube.detail"
    static let promptKey = "youtube.prompt", addKey = "youtube.add"

    /// The piece made of the video's sound at `link`, or why there is none.
    static func piece(_ link: String, text: UIText) async -> Result<URL, ProjectError> {
        guard let video = videoLink(link) else { return .failure(ProjectError(message: text["youtube.notLink"])) }
        let sound: URL
        do {
            sound = try await fetch(video, text: text)
        } catch let failure as ProjectError {
            return .failure(failure)
        } catch {
            return .failure(ProjectError(message: text.format("youtube.failed", error.localizedDescription)))
        }
        defer { try? FileManager.default.removeItem(at: sound.deletingLastPathComponent()) }
        return await RecordingPiece.make(sound, text: text)
    }

    /// A link to one video on YouTube, as typed or pasted (spaces round it dropped; youtu.be, youtube.com and its music
    /// and mobile hosts); nil for anything else.
    static func videoLink(_ typed: String) -> URL? {
        let trimmed = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed.contains("://") ? trimmed : "https://" + trimmed),
              let host = url.host?.lowercased(),
              host == "youtu.be" || host == "youtube.com" || host.hasSuffix(".youtube.com")
        else { return nil }
        return url
    }

    /// The file's name for a video's title: what Files cannot hold in a name becomes a space, at most 100 characters;
    /// "YouTube" when nothing is left. `OpenPiece.title` makes the piece's title of it.
    static func fileName(_ title: String) -> String {
        let unsafe = CharacterSet(charactersIn: "/\\:?%*|\"<>").union(.controlCharacters).union(.newlines)
        let cleaned = String(title.unicodeScalars.map { unsafe.contains($0) ? " " : Character($0) })
            .split(separator: " ", omittingEmptySubsequences: true)
            .joined(separator: " ")
        let short = String(cleaned.prefix(100)).trimmingCharacters(in: CharacterSet(charactersIn: " ."))
        return short.isEmpty ? "YouTube" : short
    }

    /// The video's best AAC sound copied into `<title>.m4a` in a new folder under the temporary folder.
    private static func fetch(_ link: URL, text: UIText) async throws -> URL {
        let video = YouTube(url: link, methods: [.local, .remote])
        guard !video.videoID.isEmpty else { throw ProjectError(message: text["youtube.notLink"]) }
        let streams = try await video.streams
        guard let stream = streams.filterAudioOnly().filter({ $0.fileExtension == .m4a }).highestAudioBitrateStream() else {
            throw ProjectError(message: text["youtube.noSound"])
        }
        let title = (try? await video.metadata)?.title ?? video.videoID
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("youtube-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let target = folder.appendingPathComponent(fileName(title)).appendingPathExtension("m4a")
        do {
            try await copySound(stream.url, to: target, text: text)
        } catch {
            try? FileManager.default.removeItem(at: folder)
            throw error
        }
        return target
    }

    /// Copies the sound at `stream` into a plain .m4a at `target`: YouTube's audio comes in fragments (DASH), which
    /// AVFoundation streams but `AVAudioFile`, which reads a recording's sound (`RecordingSound`), may not open.
    private static func copySound(_ stream: URL, to target: URL, text: UIText) async throws {
        guard let session = AVAssetExportSession(asset: AVURLAsset(url: stream), presetName: AVAssetExportPresetAppleM4A) else {
            throw ProjectError(message: text["youtube.noSound"])
        }
        session.outputURL = target
        session.outputFileType = .m4a
        await session.export()
        guard session.status == .completed else {
            throw ProjectError(message: text.format("youtube.failed", session.error?.localizedDescription ?? text["youtube.noSound"]))
        }
    }
}
