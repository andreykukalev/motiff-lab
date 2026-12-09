import SwiftUI

/// The Reference's views the map's harmony scheme draws its cards with (v1.19 plan item 5), which Insights may not name:
/// a move's voicings engraved as the Reference engraves its notes (`ReferenceNotation`), and a step on the small keyboard
/// with its marks (`MiniKeyboard`). Handed to `DnaScreen` by `ScoreScreenReactions`.
extension SchemeArt {
    static var reference: SchemeArt {
        SchemeArt(
            notes: { mei, label in AnyView(ReferenceNotation(mei: mei, label: label)) },
            keys: { keys in
                let sound = ReferenceCard.Sound(id: "scheme", title: "", notes: [], pitches: keys.sounding, low: keys.low, high: keys.high)
                let marks = MiniKeyboard.Marks(left: keys.left, arcs: keys.arcs.map { MiniKeyboard.Marks.Arc(from: $0.from, to: $0.to) },
                                               written: keys.written)
                return AnyView(MiniKeyboard(sound: sound, marks: marks))
            }
        )
    }
}
