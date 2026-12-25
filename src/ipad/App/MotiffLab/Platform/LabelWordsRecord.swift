import Foundation

/// The words of the musician's labels on this iPad (docs/labels-file.md; decision record 0044, section 2): `Labels.json`
/// beside the project files of the environment's folder, by which a label no place carries stays until the musician deletes
/// it (brief 4.11.10). Written only here and only by music-core's `library.labels.words` (`LibraryFile`); a file of a later
/// build or a damaged one is never written over, and the labels on the places work without it.
@MainActor
struct LabelWordsRecord {
    nonisolated static let fileName = "Labels.json"

    /// A change of the words, kept for its Undo: the file after it and before it.
    struct Step: Equatable, Sendable {
        let after: String
        let before: String
    }

    private let file: LibraryFile

    init(folder: URL) {
        file = LibraryFile(url: folder.appendingPathComponent(Self.fileName))
    }

    /// The record of the environment's folder now (Main's or Test's).
    static func ofThisLibrary() -> LabelWordsRecord {
        LabelWordsRecord(folder: ProjectFiles.folder)
    }

    /// The file as it is, for music-core's catalogue; nil when there is none or it cannot be read.
    var text: String? {
        if case .file(let text, _) = file.here() { text } else { nil }
    }

    /// The words of `labels`, which places carry or have just carried, are kept, each with when it was put last.
    func keep(_ labels: [PlaceLabelEntry]) async {
        guard !labels.isEmpty else { return }
        _ = await change(["used": labels.map { ["name": $0.name, "at": $0.at] }])
    }

    /// A label's word renamed or deleted; nil when nothing was changed: no such word is kept, or the file cannot be changed.
    func edit(_ edit: LabelFiles.Edit) async -> Step? {
        guard let changed = await change(edit.fields), let before = changed.before else { return nil }
        return Step(after: changed.after, before: before)
    }

    /// The step undone, while the file is still as it left it: the step that does it again; nil when it was not made.
    func undo(_ step: Step) -> Step? {
        file.holds(step.after) && file.write(step.before) ? Step(after: step.before, before: step.after) : nil
    }

    /// The file before a change and after it; nil when it changed nothing or was not made.
    private func change(_ fields: [String: Any]) async -> (before: String?, after: String)? {
        var before: String?
        let answer = await file.change(fields) { request in
            before = request["file"] as? String
            return await PieceCore.answer(.libraryLabelsWords, request)
        }
        guard let after = answer?["file"] as? String, after != before else { return nil }
        return (before, after)
    }
}
