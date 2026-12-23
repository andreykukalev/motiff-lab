import Foundation

/// A position: the bar's printed number (0 for a pickup, as music-core numbers it) and the beat as a selection counts it,
/// by the metre's top number (6/8: 1 to 6; a pickup's beats as in its full bar), with the part of the beat before it where
/// an edge of a place lies between two beats. On the screen numerals alone (`text`), for VoiceOver words (`words`), since a
/// synthesiser reads «6.2» as a fraction (kit «Полка», «Такты числами», Andrei 22.12). A stretch's address: `BarSpan`.
struct BarBeat: Equatable, Sendable {
    var bar: Int
    var beat: Int
    var part: BeatPart?

    /// bar.beat, «6.2», a pickup's «0.3», between two beats «4.2½»: the cursor's «курсор 12.1 из 106», a place's edge.
    var text: String { "\(bar).\(beat)\(part?.sign ?? "")" }

    /// The position for VoiceOver: «такт 7, доля 2», in a pickup «затакт, доля 2».
    func words(_ text: UIText) -> String {
        bar == 0 ? text.format("bars.pickupBeat", counted(text)) : text.format("notes.at", String(bar), counted(text))
    }

    /// «2», «2 с половиной»: the beat's number as VoiceOver says it.
    func counted(_ text: UIText) -> String {
        [String(beat), part?.words(text)].compactMap { $0 }.joined(separator: " ")
    }
}
