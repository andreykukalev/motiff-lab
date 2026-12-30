import Foundation

/// A label of a приём on a place of a piece (decision record 0044), as a project's summary and music-core's answers
/// carry it: the place in the working notes' ticks, the musician's word and when it was put (ISO 8601, as music-core
/// writes it).
struct PlaceLabelEntry: Equatable, Sendable {
    let onset: Int
    let end: Int
    let name: String
    let at: String
    /// Where the musician led the place's sign; nil where the page places it.
    let sign: LabelSign?

    init?(_ entry: Any) {
        guard let entry = entry as? [String: Any], let onset = (entry["onset"] as? NSNumber)?.intValue,
              let end = (entry["end"] as? NSNumber)?.intValue, let name = entry["name"] as? String,
              let at = entry["at"] as? String else { return nil }
        self.onset = onset
        self.end = end
        self.name = name
        self.at = at
        sign = LabelSign(entry["sign"])
    }

    /// The label as music-core takes it back: in a state to restore.
    var fields: [String: Any] {
        var fields: [String: Any] = ["onset": onset, "end": end, "name": name, "at": at]
        if let sign { fields["sign"] = sign.fields }
        return fields
    }

    /// The labels of a list music-core answered ("labels" of a summary, a "state", a "previous").
    static func list(_ entries: Any?) -> [PlaceLabelEntry] {
        (entries as? [Any] ?? []).compactMap { PlaceLabelEntry($0) }
    }
}

/// A label renamed or deleted in every piece at once, and that step undone (brief 4.11.10, decision record 0044):
/// music-core changes every file in one call or refuses them all (`library.labels.edit`: a file it cannot read, one a
/// later build saved, an Undo whose labels changed since), and the files are then written one by one; if one cannot be
/// written, those already written get back what they held, so the library is never left with the label renamed in
/// some pieces only. The piece on the screen takes the step on itself (`labels.edit`) and its file is written from it,
/// as its details are (`PieceDetailsFile.save(open:)`): changed in the file alone, its next save would take the step
/// back. Each file keeps its date, so no piece moves among those opened last. No words and no screen here.
enum LabelFiles {
    enum Edit: Equatable, Sendable {
        case rename(String, to: String)
        case delete(String)

        /// The edit as music-core takes it, of the pieces' files and of the words (`LabelWordsRecord`).
        var fields: [String: Any] {
            switch self {
            case .rename(let from, let to): return ["rename": ["from": from, "to": to]]
            case .delete(let name): return ["delete": name]
            }
        }
    }

    /// What a step changed, kept for its Undo: each file's labels after the step and before it. Undoing a step answers
    /// the step that does it again.
    struct Step: Equatable, Sendable {
        struct File: Equatable, Sendable {
            let url: URL
            let state: [PlaceLabelEntry]
            let previous: [PlaceLabelEntry]

            /// What puts this file's labels back, once they are still as the step left them.
            fileprivate var restoring: [String: Any] {
                ["restore": previous.map(\.fields), "expected": state.map(\.fields)]
            }
        }

        var files: [File] = []
        /// The label's word changed with them (`LabelWordsRecord`); nil when it was not kept.
        var words: LabelWordsRecord.Step?
    }

    /// The piece on the screen: its number in music-core and the file it is saved to.
    struct Open: Equatable, Sendable {
        let piece: Int32
        let url: URL
    }

    /// How a project file's text is written in place; the tests give one that fails.
    typealias Writing = (String, URL) throws -> Void

    /// A file of a step and what music-core is asked of it alone (nothing, or its labels to restore).
    private struct FileEdit {
        let url: URL
        let fields: [String: Any]
    }

    /// The piece on the screen and what music-core is asked of it.
    private struct OnScreen {
        let open: Open
        let fields: [String: Any]
    }

    /// The edit made in the project files at `urls` (the pieces that carry the label; others are left as they are) and
    /// on the piece on the screen. Throws, with nothing changed, when it cannot be made in all of them.
    static func apply(_ edit: Edit, to urls: [URL], open: Open? = nil, language: String, write: Writing = PieceDetailsFile.write(_:to:)) async throws -> Step {
        let files = urls.filter { $0 != open?.url }.map { FileEdit(url: $0, fields: [:]) }
        return try await run(files, shared: edit.fields, onScreen: open.map { OnScreen(open: $0, fields: edit.fields) }, language: language, write: write)
    }

    /// The step undone in every file it changed, the piece on the screen now on itself; throws, with nothing changed,
    /// when the labels of one of them have changed since (music-core's words say so).
    static func undo(_ step: Step, open: Open? = nil, language: String, write: Writing = PieceDetailsFile.write(_:to:)) async throws -> Step {
        let files = step.files.filter { $0.url != open?.url }.map { FileEdit(url: $0.url, fields: $0.restoring) }
        let onScreen = open.flatMap { open in step.files.first { $0.url == open.url }.map { OnScreen(open: open, fields: $0.restoring) } }
        return try await run(files, shared: [:], onScreen: onScreen, language: language, write: write)
    }

    private static func run(_ edits: [FileEdit], shared: [String: Any], onScreen: OnScreen?, language: String, write: Writing) async throws -> Step {
        var held: [Data] = []
        var files: [[String: Any]] = []
        for (index, edit) in edits.enumerated() {
            let data = try Data(contentsOf: edit.url)
            guard let text = String(data: data, encoding: .utf8) else { throw ProjectError(.unreadable) }
            held.append(data)
            files.append(edit.fields.merging(["key": String(index), "file": text]) { $1 })
        }
        let request = facadeRequest(shared.merging(["files": files, "language": language]) { $1 })
        let answer = await MusicCore.run { PieceCore.sendWithoutPiece(.libraryLabelsEdit, request) }
        guard let changed = facadeObject(answer)?["files"] as? [[String: Any]] else {
            throw ProjectError.core(FacadeAnswer.message(answer), else: .noAnswer)
        }
        var opened: Step.File?
        if let onScreen { opened = try await edited(onScreen.open, onScreen.fields) }

        var step = Step()
        var written: [Int] = []
        do {
            for file in changed {
                guard let index = (file["key"] as? String).flatMap({ Int($0) }), edits.indices.contains(index),
                      let text = file["file"] as? String else { throw ProjectError(.noAnswer) }
                try write(text, edits[index].url)
                written.append(index)
                step.files.append(Step.File(url: edits[index].url, state: PlaceLabelEntry.list(file["state"]), previous: PlaceLabelEntry.list(file["previous"])))
            }
            if let open = onScreen?.open, let opened {
                try await ProjectFiles.save(piece: open.piece, to: open.url)
                step.files.append(opened)
            }
        } catch {
            // No partial state: each file written gets back what it held, and the piece on the screen its labels.
            for index in written { try? write(String(decoding: held[index], as: UTF8.self), edits[index].url) }
            if let open = onScreen?.open, let opened { _ = try? await edited(open, opened.restoring) }
            throw error
        }
        return step
    }

    /// The step taken by the piece on the screen (`labels.edit` with `fields`); nil when it changes nothing of it.
    /// Throws music-core's refusal.
    private static func edited(_ open: Open, _ fields: [String: Any]) async throws -> Step.File? {
        let request = facadeRequest(fields)
        let answer = await MusicCore.run { PieceCore(piece: open.piece).send(.labelsEdit, request) }
        guard let object = facadeObject(answer), object["error"] == nil else {
            throw ProjectError.core(FacadeAnswer.message(answer), else: .noAnswer)
        }
        let file = Step.File(url: open.url, state: PlaceLabelEntry.list(object["state"]), previous: PlaceLabelEntry.list(object["previous"]))
        return file.state == file.previous ? nil : file
    }
}
