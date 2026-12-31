import Foundation

/// The musician's note in words that is open (canvas B-67; behavior.md, 4.11.5): a new one over a bar, begun by «Заметка» of the stylus'
/// palette, or a kept one, opened by its sign. One at a time; the one owner of which it is and of its words while they are written. Closed,
/// it is kept as it is: a new one with no words is none, a kept one emptied goes, and one that went comes back whole (`putBack`). What it
/// changes goes through the marks (`MarksModel.changeMarks`), one change after another, its words soon after they are typed. Opening it chooses no place.
@MainActor
final class NoteDesk: ObservableObject, PieceWorkKeeping {
    struct Draft: Equatable {
        /// The same from its opening to its closing, though a new note gets its `id` meanwhile.
        let opened = UUID()
        /// The kept note's; nil for a new one.
        fileprivate(set) var id: String?
        let span: Range<Double>
        fileprivate(set) var text: String {
            didSet {
                if text.count < oldValue.count {
                    full = full ?? oldValue
                } else if text != oldValue, !words.isEmpty {
                    full = nil
                }
            }
        }
        /// The words before they began to be rubbed out; nil while they are not. An emptied note comes back with them, whatever was kept meanwhile.
        fileprivate private(set) var full: String?

        /// The words as they are kept.
        var words: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    }

    /// What the piece's screen tells of a note: it went, and can be brought back, or its words could not be kept.
    enum Told { case removed, refused }

    @Published private(set) var draft: Draft? {
        didSet { if draft?.opened != oldValue?.opened || draft?.id != oldValue?.id { marks?.notesChanged() } }
    }
    /// Counts what asks for the note's panel: one opened, or the open one's own sign touched again.
    @Published private(set) var asked = 0
    var tell: (Told) -> Void = { _ in }
    /// The marks the notes are among; set once, by the model that holds this.
    weak var marks: MarksModel?
    /// The note that went last, for `putBack`.
    private var removed: MarginNote?
    /// The id music-core gave the new note kept last, by its opening: what is written of it after that changes it.
    private var added: (opened: UUID, id: String)?
    /// The new note on its way to music-core, by its opening.
    private var adding: UUID?
    private let queue = InkQueue()
    /// The words typed on their way to the piece (`write`).
    private var due: Task<Void, Never>?
    /// The piece is being opened again: nothing new is taken (`rests`).
    private var resting = false
    private static let settles: Duration = .seconds(1)

    // MARK: - Opening and closing

    /// A new note over the ticks. The notes hidden in the notes show again with it.
    func start(over span: Range<Double>) {
        guard !resting else { return }
        keepOpen()
        show(Draft(id: nil, span: span, text: ""))
    }

    /// A kept note, by its id; the open one stays as it is.
    func open(_ id: String) {
        guard !resting else { return }
        if draft?.id == id { return asked += 1 }
        let leaving = keepOpen()
        // Once the one before is kept: it may be the very note its sign was touched for.
        queue.then { [weak self] in
            guard let self, !resting, draft?.opened == leaving, let note = marks?.marks.notes.first(where: { $0.id == id }) else { return }
            show(Draft(id: id, span: note.span, text: note.text))
        }
    }

    private func show(_ next: Draft) {
        draft = next
        asked += 1
        if marks?.hiddenLayers.contains("notes") == true { marks?.showLayers(["notes"], true) }
    }

    func write(_ text: String) {
        guard !resting, draft != nil else { return }
        draft?.text = text
        guard due == nil else { return }
        due = Task { [weak self] in
            guard (try? await Task.sleep(for: Self.settles)) != nil else { return }
            self?.due = nil
            await self?.keepLast()
        }
    }

    /// «Готово», the panel's × or another panel in its place.
    func close() {
        keepOpen()
        draft = nil
    }

    /// «Удалить»: the open note goes, its words as they are now kept for the way back.
    func delete() {
        guard !resting, let gone = draft else { return }
        draft = nil
        queue.then { [weak self] in await self?.remove(gone) }
    }

    /// «Вернуть»: the note that went last, where and as it was.
    func putBack() {
        guard !resting, let note = removed else { return }
        removed = nil
        queue.then { [weak self] in
            guard let self else { return }
            if await !add(note.span, note.text, at: note.createdAt) { tell(.refused) }
        }
    }

    // MARK: - Keeping

    func keepLast() async {
        if let open = draft { queue.then { [weak self] in await self?.keep(open, closing: false) } }
        await queue.settled()
    }

    func rests(_ on: Bool) {
        if on { close() }
        resting = on
    }

    /// Asks for the open note to be kept as it is being left; which it was.
    @discardableResult
    private func keepOpen() -> UUID? {
        guard let open = draft else { return nil }
        queue.then { [weak self] in await self?.keep(open, closing: true) }
        return open.opened
    }

    /// The note's words kept as they are. Emptied, a kept note goes only as it is left.
    private func keep(_ note: Draft, closing: Bool) async {
        if let kept = kept(note) {
            if note.words.isEmpty {
                if closing { await remove(note) }
            } else if note.words != kept.text, await !change(.noteChange, ["id": kept.id, "text": note.words]) {
                tell(.refused)
            }
        } else if note.id == nil, !note.words.isEmpty {
            adding = note.opened
            if await !add(note.span, note.words, at: Self.now()) { tell(.refused) }
            adding = nil
        }
    }

    /// The marks change from `old` to `new`, told before they are shown: a new note just kept has its id, so it never shows twice.
    func marksChange(from old: MarksShelf, to new: MarksShelf) {
        guard let opened = adding, let id = new.notes.first(where: { note in !old.notes.contains { $0.id == note.id } })?.id else { return }
        adding = nil
        added = (opened, id)
        if draft?.opened == opened { draft?.id = id }
    }

    /// The note as music-core has it; nil for a new one not kept yet.
    private func kept(_ note: Draft) -> MarginNote? {
        let id = note.id ?? (added?.opened == note.opened ? added?.id : nil)
        return marks?.marks.notes.first { $0.id == id }
    }

    /// Takes the note away, and has it for the way back: with the words it was left with, or those it had where they were rubbed out.
    private func remove(_ note: Draft) async {
        var gone = MarginNote(id: "", onset: note.span.lowerBound, end: note.span.upperBound, firstBar: 0, lastBar: 0, addressSpoken: "", text: "",
                              createdAt: Self.now())
        if let kept = kept(note) {
            guard await change(.noteRemove, ["id": kept.id]) else { return tell(.refused) }
            gone = kept
            let full = note.full?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if !full.isEmpty { gone.text = full }
        }
        if !note.words.isEmpty { gone.text = note.words }
        guard !gone.text.isEmpty else { return }
        removed = gone
        tell(.removed)
    }

    /// With the parts of a second, by which notes on one bar keep their order.
    private static func now() -> String {
        let format = ISO8601DateFormatter()
        format.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return format.string(from: Date())
    }

    private func add(_ span: Range<Double>, _ words: String, at written: String) async -> Bool {
        await change(.noteAdd, ["span": ["onset": Int(span.lowerBound), "end": Int(span.upperBound)], "text": words, "now": written])
    }

    private func change(_ call: PieceCore.Call, _ request: [String: Any]) async -> Bool {
        guard let marks, let piece = marks.score?.pieceId else { return false }
        return await marks.changeMarks(piece, call, request)
    }
}
