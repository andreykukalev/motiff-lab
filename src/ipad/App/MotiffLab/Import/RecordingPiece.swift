import Foundation

/// A recording picked on Add piece made a new piece (v1.1, finding 29; ADR 0030, «Add an original without recognising it»):
/// free and on the device. music-core makes a piece that is only that recording, with no notes (`open` with "recording",
/// project file version 17); its sound is copied where Sources keeps a recording's (`OriginalSounds`), and the piece is
/// saved to a new project file titled by the recording's name, cleaned (`OpenPiece.title`, v1.13). Nothing leaves the iPad
/// here: the notes are recognised later with «Распознать · Pro» on its row in Sources, which says where the sound goes.
enum RecordingPiece {
    /// Why no piece was made (its words: ImportWords.swift): music-core did not open the recording (its words, nil when it
    /// said none), its sound could not be kept on this iPad, or the project file was not saved.
    enum Failure: Error, Equatable {
        case unopened(String?)
        case soundNotKept
        case notSaved(ProjectError)
    }

    /// The new piece's project file, music-core writing in `language`, or why there is none. The player's file is only read.
    static func make(_ picked: URL, language: String) async -> Result<URL, Failure> {
        let sound = await Task.detached(priority: .userInitiated) { OriginalSounds.picked(picked) }.value
        let request = facadeRequest(request(sound, language: language, now: Date()))
        let opened = await MusicCore.run { MusicCore.open(fileName: sound.fileName, data: sound.data ?? Data(), request: request) }
        guard let object = facadeObject(opened), let piece = (object["piece"] as? NSNumber)?.int32Value, piece > 0 else {
            return .failure(.unopened(facadeObject(opened)?["message"] as? String))
        }
        guard let project = (object["project"] as? [String: Any])?["id"] as? String,
              let original = (object["recording"] as? [String: Any])?["id"] as? String,
              OriginalSounds.keep(picked, project: project, original: original) else {
            _ = await MusicCore.run { MusicCore.close(piece: piece) }
            return .failure(.soundNotKept)
        }
        let saved = await ProjectFiles.saveNew(piece: piece, title: OpenPiece.title(of: sound.fileName, given: nil, own: PieceSummary(answer: opened)))
        // A piece not saved keeps no sound on this iPad.
        if case .failure = saved { try? FileManager.default.removeItem(at: OriginalSounds.folder(project: project)) }
        return saved.mapError(Failure.notSaved)
    }

    /// The fields of `open` for the recording: the language, the time, this iPad as the device that keeps the sound, and
    /// "recording" with its length when the iPad can read it; its bytes, sent as the file's data, give its fingerprint.
    static func request(_ sound: OriginalSounds.Picked, language: String, now: Date) -> [String: Any] {
        var recording: [String: Any] = [:]
        if let milliseconds = sound.milliseconds { recording["durationMs"] = milliseconds }
        return ["language": language, "now": ISO8601DateFormatter().string(from: now), "device": "ipad", "recording": recording]
    }
}
