import Foundation

/// One of the musician's own observations about music (brief 4.14.9): their words and when they were written, as
/// music-core writes a time (`VersionEntry.date` reads it).
struct OwnObservation: Identifiable, Equatable, Sendable {
    let id: String
    let text: String
    let createdAt: String

    /// Whether `words` are something to write.
    static func writes(_ words: String) -> Bool {
        words.contains { !$0.isWhitespace }
    }

    /// The observations of an `observations.*` answer, the latest written first.
    static func of(_ answer: [String: Any]) -> [OwnObservation] {
        (answer["observations"] as? [[String: Any]] ?? []).compactMap { row in
            guard let id = row["id"] as? String, let text = row["text"] as? String, let createdAt = row["createdAt"] as? String else { return nil }
            return OwnObservation(id: id, text: text, createdAt: createdAt)
        }
    }
}

/// The musician's own observations on this iPad (docs/observations-file.md; decision record 0045, section 7):
/// `Observations.json` beside the project files of the environment's folder, common to all pieces, written only here and
/// only by music-core's `observations.*` answers (`LibraryFile`). It needs no sign-in, network or AI; its words leave the
/// iPad only within a question to the assistant, under the consent (`AssistantAsker`). Each edit gives the observations
/// after it, nil when it was not made (the file is a later build's or damaged, or would not be written).
@MainActor
struct ObservationsRecord {
    nonisolated static let fileName = "Observations.json"

    private let file: LibraryFile
    /// How music-core answers a call; a test puts a step of its own before it.
    var core: (PieceCore.NoPiece, [String: Any]) async -> [String: Any]? = PieceCore.answer

    init(folder: URL) {
        file = LibraryFile(url: folder.appendingPathComponent(Self.fileName))
    }

    /// The record of the environment's folder now (Main's or Test's).
    static func ofThisLibrary() -> ObservationsRecord {
        ObservationsRecord(folder: ProjectFiles.folder)
    }

    /// The file as it is, for music-core to read in a question's context; nil when there is none or it cannot be read.
    var text: String? {
        if case .file(let text, _) = file.here() { text } else { nil }
    }

    /// The observations here, and whether they are a later build's (read-only); none while there is no file, nil when
    /// the file cannot be read.
    func observations() async -> (observations: [OwnObservation], readOnly: Bool)? {
        switch file.here() {
        case .absent: return ([], false)
        case .unreadable: return nil
        case .file(let text, _):
            guard let answer = await core(.observations, ["file": text]) else { return nil }
            return (OwnObservation.of(answer), answer["readOnly"] as? Bool ?? false)
        }
    }

    /// The observations with the new one, and which one it is.
    func add(_ words: String) async -> (observations: [OwnObservation], added: OwnObservation)? {
        guard let answer = await change(.observationsAdd, ["text": words]) else { return nil }
        let observations = OwnObservation.of(answer)
        return observations.first { $0.id == answer["id"] as? String }.map { (observations: observations, added: $0) }
    }

    func edit(_ id: String, _ words: String) async -> [OwnObservation]? {
        await change(.observationsEdit, ["id": id, "text": words]).map(OwnObservation.of)
    }

    /// The observation deleted: those left, and the one gone whole, as `restore` puts it back.
    func delete(_ id: String) async -> (left: [OwnObservation], removed: [String: Any])? {
        guard let answer = await change(.observationsDelete, ["id": id]), let removed = answer["removed"] as? [String: Any] else { return nil }
        return (OwnObservation.of(answer), removed)
    }

    func restore(_ removed: [String: Any]) async -> [OwnObservation]? {
        await change(.observationsRestore, ["observation": removed]).map(OwnObservation.of)
    }

    private func change(_ call: PieceCore.NoPiece, _ fields: [String: Any]) async -> [String: Any]? {
        await file.change(fields, by: { await core(call, $0) })
    }
}
