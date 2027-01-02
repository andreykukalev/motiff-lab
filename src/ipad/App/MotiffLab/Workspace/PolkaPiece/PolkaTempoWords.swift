import Foundation

/// The notes' tempo in words (kit of 29.12, «Темп»): the number that sounds, in the note the meter counts, and its share of
/// the piece's own. While the beats are not known (a recording's own clock) the share stands alone. One way for the
/// shelf, its window, the notices and what the assistant did.
struct PolkaTempoWords {
    let text: UIText
    let reading: TempoReading?

    init(_ text: UIText, _ reading: TempoReading?) {
        self.text = text
        self.reading = reading.flatMap { $0.known ? $0 : nil }
    }

    /// «♪ = 101», else «0.7×».
    func number(_ share: Double) -> String { reading?.heardText(at: share) ?? times(share) }

    /// «101», else «0.7×».
    func beats(_ share: Double) -> String { reading.map { String($0.heard(at: share)) } ?? times(share) }

    /// «(0.7×)» beside the number; nil where the number is the share.
    func share(_ share: Double) -> String? { reading == nil ? nil : "(\(times(share)))" }

    /// «0,7×» under the number on the shelf, where the canvas writes it alone and as the language does (NT-01, IN-21); nil where the number
    /// is the share.
    func underNumber(_ share: Double) -> String? {
        reading == nil ? nil : times(share).replacingOccurrences(of: ".", with: text.locale.decimalSeparator ?? ".")
    }

    /// «14 (0.1×)».
    func end(_ share: Double) -> String { [beats(share), self.share(share)].compactMap { $0 }.joined(separator: " ") }

    /// «восьмая 101 в минуту», else «0.7 от темпа пьесы»: a number among words, for VoiceOver, which reads no note signs.
    func spokenNumber(_ share: Double) -> String {
        reading.map { text.format("polkaPiece.tempo.spoken", text["polkaPiece.note.one.\($0.counted.name)"], String($0.heard(at: share))) }
            ?? spokenShare(share)
    }

    /// «восьмая 101 в минуту, 0.7 от темпа пьесы».
    func spoken(_ share: Double) -> String {
        reading == nil ? spokenShare(share) : spokenNumber(share) + ", " + spokenShare(share)
    }

    /// A ready share: «0.25 от темпа пьесы, восьмая 36».
    func spokenPreset(_ share: Double) -> String {
        [spokenShare(share), reading.map { text["polkaPiece.note.one.\($0.counted.name)"] + " " + String($0.heard(at: share)) }]
            .compactMap { $0 }.joined(separator: ", ")
    }

    /// Shown and said: «♪ = 101 (0.7×)».
    func said(_ share: Double) -> SaidWords {
        SaidWords(shown: [number(share), self.share(share)].compactMap { $0 }.joined(separator: " "), spoken: spoken(share))
    }

    private func spokenShare(_ share: Double) -> String { text.format("polkaPiece.tempo.share", TempoShare.text(share)) }
    private func times(_ share: Double) -> String { TempoShare.text(share) + "×" }
}
