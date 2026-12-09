import Foundation

/// Where the Reference opens when something else opens it at a place (the Assistant links, 2026-12-09): a key on the circle
/// of fifths, a chord's or a scale's card, the explorer in a texture; nil opens it as before, on the piece's key.
enum ReferenceStart: Equatable, Sendable {
    /// Тональности on the piece's key, as the Reference opens by itself.
    case keys
    /// Тональности, the key's card: "fifths" and the mode, as reference.key takes them.
    case key(fifths: Int, minor: Bool)
    /// Аккорды и гаммы, a chord's card on its root ("step", "alter") and chord ("type"), as reference.chord takes them.
    case chord(step: Int, alter: Int, type: String)
    /// Аккорды и гаммы, a chord ("type") on the root chosen there, C major the first time.
    case chordType(String)
    /// Аккорды и гаммы, a scale ("form") on the root chosen there.
    case scale(String)
    /// Исследователь, playing in a texture ("together", "arpeggio", "broken", "alberti").
    case explorer(String)
}
