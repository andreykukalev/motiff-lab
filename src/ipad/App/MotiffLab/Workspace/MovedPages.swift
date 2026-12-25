import Foundation

/// The pages of the piece's notes in another key than written («Тональность», v1.10): laid out on the piece's own lines,
/// once for each key, and kept until the notes change.
@MainActor
final class MovedPages {
    /// The pages made, by their semitones from the written notes, the newest last; those that could not be are not tried
    /// again until the notes change.
    private var made: [(semitones: Int, engraving: Engraving)] = []
    private var failed: Set<Int> = []
    /// How many times the pages were forgotten: ones made for notes that changed meanwhile are not kept.
    private var forgotten = 0
    private static let kept = 4

    /// The notes changed, or their lines: each key is laid out again when next shown.
    func forget() {
        made = []
        failed = []
        forgotten += 1
    }

    /// The pages `semitones` from the written notes; nil when they cannot be laid out (E-key-8).
    func engraving(of piece: OpenPiece, semitones: Int) async -> Engraving? {
        guard !failed.contains(semitones) else { return nil }
        if let kept = made.first(where: { $0.semitones == semitones }) { return kept.engraving }
        let id = piece.id, title = piece.title, since = forgotten
        let laid = try? await MusicCore.run { Engraver.engrave(piece: id, title: title, semitones: semitones) }.get()
        guard forgotten == since else { return laid }
        if let laid {
            made.append((semitones, laid))
            made = Array(made.suffix(Self.kept))
        } else {
            failed.insert(semitones)
        }
        return laid
    }
}
