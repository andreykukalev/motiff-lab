import Foundation

#if DEBUG
/// `-ml-screens-recording` (the UI tests' walk, Debug builds only): the library, after `ScreensHook.start` has cleared
/// and filled it, gets a piece that is only a recording, «Этюд на слух», made as «Добавить пьесу» makes one
/// (`RecordingPiece.make`) from a tone that swells and fades, 50 seconds long: two rows of the wave on either shape of
/// the screen, loud and quiet stretches to see in them. `-ml-screens-materials`: it gets «Пьеса с записью», the example
/// piece's notes with the same tone beside them as a recording, added as Sources adds one (`sources.original.add`, its
/// sound kept on this iPad), for the walk between the notes and a recording. Here, not in ScreensHook: Platform does not
/// use Import.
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

    /// The example piece opened, given the recording at `picked` as an original whose sound this iPad keeps, saved as
    /// `notesTitle` and closed.
    @MainActor
    private static func addToNotes(_ picked: URL, language: String) async {
        guard let example = OpenPiece.example,
              case .success(let opened) = await OpenPiece.open(fileName: example.fileName, data: example.data, language: language, title: notesTitle),
              let project = opened.own?.id else { return }
        let id = opened.id
        let sound = OriginalSounds.picked(picked)
        var fields: [String: Any] = ["kind": "audio", "fileName": sound.fileName, "kept": "device", "device": "ipad", "here": [String](),
                                     "now": ISO8601DateFormatter().string(from: Date())]
        if let milliseconds = sound.milliseconds { fields["durationMs"] = milliseconds }
        if let data = sound.data { fields["data"] = data.base64EncodedString() }
        let request = facadeRequest(fields)
        let answer = await MusicCore.run { PieceCore(piece: id).send(.sourcesOriginalAdd, request) }
        if let original = facadeObject(answer)?["id"] as? String, OriginalSounds.keep(picked, project: project, original: original) {
            try? await ProjectFiles.save(ProjectFiles.newURL(for: notesTitle), open: id, title: notesTitle, composer: nil, tags: [])
        }
        _ = await MusicCore.run { MusicCore.close(piece: id) }
    }

    /// A 440 Hz tone whose loudness goes up and down every four seconds.
    private static func tone() -> [Int16] {
        let rate = RecordingSound.sampleRate
        return (0..<Int(rate) * seconds).map { index in
            let time = Double(index) / rate
            let loudness = 1_500 + 6_500 * abs(sin(time * .pi / 4))
            return Int16(loudness * sin(time * 2 * .pi * 440))
        }
    }
}
#endif
