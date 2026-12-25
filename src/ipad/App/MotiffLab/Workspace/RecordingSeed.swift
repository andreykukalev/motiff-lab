import Foundation

#if DEBUG
/// `-ml-screens-recording` (the UI tests' walk, Debug builds only): the library, after `ScreensHook.start` has cleared
/// and filled it, gets a piece that is only a recording, «Этюд на слух», made as «Добавить пьесу» makes one
/// (`RecordingPiece.make`) from a tone that swells and fades, 50 seconds long: two rows of the wave on either shape of
/// the screen, loud and quiet stretches to see in them. `-ml-screens-materials`: it gets «Пьеса с записью», the example
/// piece's notes with the same tone beside them as a recording, added as Sources adds one (`OriginalSounds.add`, its
/// sound kept on this iPad), for the walk between the notes and a recording. `-ml-screens-incoming <what>`: once the
/// library is on the screen, a file comes as from another app (`arrive`): `sound`, the tone as «Урок.wav» in the app's
/// Inbox; `asked`, the same each time the test asks for it (`asks`), in an app that runs already; `protected`, a bought track's file, «Autumn-live.m4p»; `video`, the tone shown as a video's sound (the walk
/// has no video, and «Звук из видео» reads only the sound). Here, not in ScreensHook: Platform does not use Import.
enum RecordingSeed {
    static let title = "Этюд на слух"
    static let notesTitle = "Пьеса с записью"
    private static let seconds = 50
    @MainActor private static var used = false

    /// Makes the pieces the launch asks for; once a launch.
    @MainActor
    static func make(language: String, arguments: [String] = ProcessInfo.processInfo.arguments) async {
        let alone = arguments.contains("-ml-screens-recording")
        let beside = arguments.contains("-ml-screens-materials")
        guard alone || beside, !used else { return }
        used = true
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("recording-seed-\(UUID().uuidString)")
        let picked = folder.appendingPathComponent("\(title).wav")
        defer { try? FileManager.default.removeItem(at: folder) }
        let written = await Task.detached(priority: .userInitiated) { () -> Bool in
            guard (try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)) != nil else { return false }
            return (try? RecordingSound.wav(tone()[...]).write(to: picked)) != nil
        }.value
        guard written else { return }
        if alone { _ = await RecordingPiece.make(picked, language: language) }
        if beside { await addToNotes(picked, language: language) }
    }

    /// What `-ml-screens-incoming` names comes to the intake, as `onOpenURL` hands it a file (the video straight to
    /// «Звук из видео», since the file is a sound's). Its files go as the intake is done with them.
    @MainActor
    static func arrive(arguments: [String] = ProcessInfo.processInfo.arguments) async {
        guard let index = arguments.firstIndex(of: "-ml-screens-incoming"), arguments.indices.contains(index + 1) else { return }
        let what = arguments[index + 1]
        if what == "asked" { return arriveWhenAsked() }
        let inbox = RecordingIntake.documents.appendingPathComponent("Inbox", isDirectory: true)
        let folder = what == "video" ? FileManager.default.temporaryDirectory.appendingPathComponent("video-seed-\(UUID().uuidString)") : inbox
        let file = folder.appendingPathComponent(what == "protected" ? "Autumn-live.m4p" : what == "video" ? "Концерт.wav" : "Урок.wav")
        let written = await Task.detached(priority: .userInitiated) { () -> Bool in
            guard (try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)) != nil else { return false }
            return (try? RecordingSound.wav(tone()[...]).write(to: file)) != nil
        }.value
        guard written else { return }
        if what == "video" {
            PolkaIntake.shared.show(VideoSoundSession(video: file, origin: .file, temporary: folder))
        } else {
            PolkaIntake.shared.arrived(file)
        }
    }

    /// The Darwin notification by which a test, another process, asks for the sound (SpeedMore.swift names the same).
    private static let asks = "lab.motiff.screens.incoming"

    /// Observes `asks` for as long as the app runs.
    private static func arriveWhenAsked() {
        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), nil, { _, _, _, _, _ in
            Task { @MainActor in await RecordingSeed.arrive(arguments: ["-ml-screens-incoming", "sound"]) }
        }, asks as CFString, nil, .deliverImmediately)
    }

    /// The example piece opened, given the recording at `picked` as an original whose sound this iPad keeps, titled
    /// `notesTitle` (the score's own title would name its line otherwise), saved and closed.
    @MainActor
    private static func addToNotes(_ picked: URL, language: String) async {
        guard let example = OpenPiece.example,
              case .success(let opened) = await OpenPiece.open(fileName: example.fileName, data: example.data, language: language, title: notesTitle),
              let project = opened.own?.id else { return }
        let id = opened.id
        guard case .success = await OriginalSounds.add(picked, to: id, project: project, now: SourcesController.now()) else {
            _ = await MusicCore.run { MusicCore.close(piece: id) }
            return
        }
        // Titled in its details, as the library's line reads it, then saved to a new project file and closed.
        _ = await MusicCore.run { PieceCore(piece: id).send(.projectMetadata, facadeRequest(["title": notesTitle])) }
        _ = await ProjectFiles.saveNew(piece: id, title: notesTitle)
    }

    /// A 440 Hz tone, `seconds` long, whose loudness goes up and down every `swell` seconds. The takes of `WorkedTakesSeed` too.
    static func tone(seconds: Int = seconds, swell: Double = 4) -> [Int16] {
        let rate = RecordingSound.sampleRate
        return (0..<Int(rate) * seconds).map { index in
            let time = Double(index) / rate
            let loudness = 1_500 + 6_500 * abs(sin(time * .pi / swell))
            return Int16(loudness * sin(time * 2 * .pi * 440))
        }
    }
}
#endif
