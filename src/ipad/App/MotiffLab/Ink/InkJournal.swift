import Foundation

/// The steps of the pen on an open piece, kept on this iPad so that «назад» and «вперёд» go on after the app was closed with the
/// piece open, by the system or by the musician (behavior.md, 4.11.9; #1300). One file, of the piece opened last: a line of JSON
/// for the piece and for each step made, taken back or done again, each added as it happens, so a line the app was closed in the
/// middle of loses that one alone. Never in the piece's file, and gone as the piece is left (`forget`), not as it opens again in
/// its place. The disk's work runs off the main thread, in order; a step that cannot be written is still there while the app runs.
final class InkJournal: @unchecked Sendable {
    enum Line {
        case step(InkStep), back, again

        var move: InkHistory.Move {
            switch self {
            case .step: .made
            case .back: .back
            case .again: .again
            }
        }

        var fields: [String: Any] {
            switch self {
            case .step(let step):
                ["added": step.added, "removed": step.removed, "strokes": step.strokes, "labels": step.labels?.fields ?? [:],
                 "colouring": step.colouring.fields]
            case .back: ["back": true]
            case .again: ["again": true]
            }
        }

        init?(_ fields: [String: Any]) {
            if let added = fields["added"] as? [String] {
                self = .step(InkStep(added: added, removed: fields["removed"] as? [[String: Any]] ?? [], strokes: fields["strokes"] as? [[String: Any]] ?? [],
                                     colouring: Recolouring(fields["colouring"]), labels: LabelStep(fields["labels"])))
            } else if fields["back"] != nil {
                self = .back
            } else if fields["again"] != nil {
                self = .again
            } else {
                return nil
            }
        }
    }

    /// The one queue of the files, and the journal that writes each: another piece's takes the file over, and the last one's
    /// late lines and its removal then do nothing.
    private final class Desk: @unchecked Sendable {
        let queue = DispatchQueue(label: "motiff.ink-journal", qos: .utility)
        var writers: [URL: (journal: UUID, file: FileHandle)] = [:]
    }

    /// The file of the notes' steps.
    static let notes = steps("notes")
    /// The file of the steps on a PDF's pages, never one with the notes' (behavior.md, 4.11.9).
    static let pages = steps("pages")

    private static func steps(_ name: String) -> URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("InkSteps/\(name).jsonl")
    }

    private static let desk = Desk()
    private let id = UUID()
    private let piece: String
    private let file: URL

    /// `piece`: the project's own id. `file`: the notes' steps', but for a test.
    init(piece: String, file: URL = InkJournal.notes) {
        self.piece = piece
        self.file = file
    }

    /// The steps left of the piece, as they fit its strokes now (`InkHistory.fitting`); none of another piece. From here on this
    /// journal writes the file, begun again with those steps.
    @MainActor
    func open(with present: Set<String>) async -> InkHistory {
        let file = file
        let text = await withCheckedContinuation { read in
            Self.desk.queue.async { read.resume(returning: (try? String(contentsOf: file, encoding: .utf8)) ?? "") }
        }
        let history = Self.history(text, of: piece).fitting(present)
        goOn(with: history)
        return history
    }

    /// Adds a line.
    func add(_ line: Line) {
        let data = Self.data(line.fields)
        write { [file, id] in
            if let writer = Self.desk.writers[file], writer.journal == id { try? writer.file.write(contentsOf: data) }
        }
    }

    /// The steps kept in the `files` are over, whichever journal writes them: the musician left the piece (LibraryModel's `pieceLeft`), or
    /// other notes became its main ones (PolkaPieceReopening).
    static func forget(_ files: [URL] = [notes, pages]) {
        desk.queue.async {
            for file in files {
                try? desk.writers[file]?.file.close()
                desk.writers[file] = nil
                try? FileManager.default.removeItem(at: file)
            }
        }
    }

    /// Ends once all that was asked before is on the disk.
    func settled() async {
        await withCheckedContinuation { done in Self.desk.queue.async { done.resume() } }
    }

    private func write(_ work: @escaping @Sendable () -> Void) {
        Self.desk.queue.async(execute: work)
    }

    /// This journal writes the file from here on, begun again with the steps of `history`, whichever piece's it was.
    func goOn(with history: InkHistory) {
        let steps = history.done + history.undone.reversed()
        let lines = [["piece": piece]] + steps.map { Line.step($0).fields } + history.undone.map { _ in Line.back.fields }
        let data = lines.map(Self.data).reduce(Data(), +)
        write { [file, id] in
            try? Self.desk.writers[file]?.file.close()
            Self.desk.writers[file] = nil
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            guard (try? data.write(to: file, options: .atomic)) != nil, let handle = try? FileHandle(forWritingTo: file) else { return }
            _ = try? handle.seekToEnd()
            Self.desk.writers[file] = (id, handle)
        }
    }

    private static func data(_ fields: [String: Any]) -> Data {
        guard JSONSerialization.isValidJSONObject(fields), let data = try? JSONSerialization.data(withJSONObject: fields) else { return Data() }
        return data + Data("\n".utf8)
    }

    /// The history the lines tell, where the first names the piece; a line that cannot be read is left out.
    static func history(_ text: String, of piece: String) -> InkHistory {
        let lines = text.split(separator: "\n").map { (try? JSONSerialization.jsonObject(with: Data($0.utf8))) as? [String: Any] ?? [:] }
        var history = InkHistory()
        guard lines.first?["piece"] as? String == piece else { return history }
        for line in lines.dropFirst().compactMap(Line.init) {
            switch line {
            case .step(let step): history.record(step)
            case .back: _ = history.undo()
            case .again: _ = history.redo()
            }
        }
        return history
    }
}
