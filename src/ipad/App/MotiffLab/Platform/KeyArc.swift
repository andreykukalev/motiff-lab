/// A note's move on the keys, from one key to the one it went to (MIDI numbers): the small arc over a keyboard that shows
/// how a hand goes from one chord to the next (v1.19, the map's move card, drawn by the Reference's `MiniKeyboard`).
struct KeyArc: Equatable, Sendable {
    var from: Int
    var to: Int
}
