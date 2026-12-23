import Foundation

#if DEBUG
/// `-ml-screens-worked` (the UI tests' walk, Debug builds only): the library, after `ScreensHook.start` has cleared it,
/// gets «К Элизе» as a pianist has it after some work: the example piece with the musician's own phrases, «тема»
/// (0.3–4.2), 4.3–8, 9–15.2 in two parts (9–11, 12–15.2), «тема снова» (15.3–19.2) and 19.3–23, each set by the
/// request the pencil and the open strip send (`phrases.edit`), so the walk starts where that work left off. What the
/// walk then does to them it does by touch. The ticks are the example's: `WorkedPiece` of the walk knows the same. With
/// `-ml-screens-takes` its musician recorded themselves too (`WorkedTakesSeed`).
enum WorkedPieceSeed {
    static let title = "К Элизе"
    @MainActor private static var used = false

    /// The phrases' boundaries, the second part's start and the names, by the tick each phrase starts at.
    private static let ends = [2880, 5760, 10560, 13440, 16560]
    private static let secondPart = 7920
    private static let names = [0: "тема", 10560: "тема снова"]

    /// Makes the piece when the launch asks for it; once a launch.
    @MainActor
    static func make(language: String, arguments: [String] = ProcessInfo.processInfo.arguments) async {
        guard arguments.contains("-ml-screens-worked"), !used, let example = OpenPiece.example else { return }
        used = true
        guard case .success(let opened) = await OpenPiece.open(fileName: example.fileName, data: example.data, language: language, title: title)
        else { return }
        let piece = PieceCore(piece: opened.id)
        let edits = ends.map { facadeRequest(["start": $0]) } + [facadeRequest(["split": secondPart])]
            + names.map { facadeRequest(["name": ["at": $0.key, "part": false, "name": $0.value] as [String: Any]]) }
        _ = await MusicCore.run { () -> String in
            for edit in edits { _ = piece.send(.phrasesEdit, edit) }
            // Titled in its details, as the library's line reads it.
            return piece.send(.projectMetadata, facadeRequest(["title": title]))
        }
        _ = await ProjectFiles.saveNew(piece: opened.id, title: title)
        if arguments.contains("-ml-screens-takes"), let project = opened.own?.id { await WorkedTakesSeed.make(of: project) }
    }
}
#endif
