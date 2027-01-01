import Foundation

/// A message that has not gone yet, as the musician may read it before they delete it (MSG-15).
struct FeedbackWaiting: Identifiable, Equatable, Sendable {
    let id: UUID
    let text: String
}

/// Where the messages to us lie on this iPad until they go: the one draft with its picture, and the messages that wait, each in
/// the file of its request's body. Apart from the pieces, never online, never in a package. An actor: every read and write in
/// the order asked for, off the main thread, for a picture is megabytes.
actor FeedbackStore {
    private let folder: URL
    private var draftFile: URL { folder.appendingPathComponent("draft.json") }
    private var pictureFile: URL { folder.appendingPathComponent("draft").appendingPathExtension("jpg") }
    private lazy var keptPicture: Data? = try? Data(contentsOf: pictureFile)
    private var outbox: URL { folder.appendingPathComponent("Outbox", isDirectory: true) }

    init(folder: URL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Feedback", isDirectory: true)) {
        self.folder = folder
    }

    // MARK: The draft

    /// The draft kept, unless its message is already among those that wait: the app ended while it was being sent.
    func draft() -> (draft: FeedbackDraft, picture: Data?)? {
        guard let data = try? Data(contentsOf: draftFile), let draft = try? JSONDecoder().decode(FeedbackDraft.self, from: data) else { return nil }
        guard !files().contains(where: { Self.id(of: $0) == draft.id }) else {
            removeDraft()
            return nil
        }
        return (draft, keptPicture)
    }

    /// Keeps the draft in place of the one before. Its picture, megabytes, is written only when it is another.
    func keep(_ draft: FeedbackDraft, picture: Data?) {
        if picture != keptPicture {
            if let picture { write({ picture }, to: pictureFile) } else { try? FileManager.default.removeItem(at: pictureFile) }
            keptPicture = picture
        }
        write({ try JSONEncoder().encode(draft) }, to: draftFile)
    }

    func removeDraft() {
        try? FileManager.default.removeItem(at: draftFile)
        try? FileManager.default.removeItem(at: pictureFile)
        keptPicture = nil
    }

    // MARK: The messages that wait

    /// The messages that wait, the oldest first. A file that cannot be read is left out and left where it is.
    func waiting() -> [FeedbackWaiting] {
        files().compactMap { file in
            guard let data = try? Data(contentsOf: file), let message = try? JSONDecoder().decode(FeedbackMessage.self, from: data) else { return nil }
            return FeedbackWaiting(id: message.id, text: message.text)
        }
    }

    /// Puts a message among those that wait; false when the iPad could not write it.
    func add(_ id: UUID, body: Data, at now: Date = Date()) -> Bool {
        remove(id)
        let name = String(format: "%014.0f", now.timeIntervalSince1970 * 1000) + Self.between + id.uuidString + ".json"
        return write({ body }, to: outbox.appendingPathComponent(name))
    }

    func body(of id: UUID) -> Data? {
        files().first { Self.id(of: $0) == id }.flatMap { try? Data(contentsOf: $0) }
    }

    func remove(_ id: UUID) {
        for file in files() where Self.id(of: file) == id { try? FileManager.default.removeItem(at: file) }
    }

    /// A message's file is named for when it was sent, so that names sort by age, and for its id.
    private static let between = "~"

    private static func id(of file: URL) -> UUID? {
        file.deletingPathExtension().lastPathComponent.components(separatedBy: between).last.flatMap(UUID.init(uuidString:))
    }

    private func files() -> [URL] {
        ((try? FileManager.default.contentsOfDirectory(at: outbox, includingPropertiesForKeys: nil)) ?? [])
            .filter { Self.id(of: $0) != nil }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    @discardableResult
    private func write(_ data: () throws -> Data, to file: URL) -> Bool {
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data().write(to: file, options: .atomic)
            return true
        } catch {
            return false
        }
    }
}
