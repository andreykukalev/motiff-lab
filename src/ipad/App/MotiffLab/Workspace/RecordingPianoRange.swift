import CoreGraphics

/// The keys of a piano from one white key to another, as they lie side by side (canvas ZV-30): where each one is on a keyboard of any
/// width. Keys go by their MIDI numbers.
struct RecordingPianoRange: Equatable, Sendable {
    /// From the C two octaves under middle C, 26 white keys.
    static let least = RecordingPianoRange(lowest: 36, highest: 79)
    /// The piano's own ends.
    static let whole = RollAnswer.piano
    /// A black key's width and height, of a white one's.
    static let black = CGSize(width: 0.65, height: 0.59)
    /// The seven white keys of an octave from C, and all twelve's places among them: a black key lies after the white one named.
    private static let places = [0, 0, 1, 1, 2, 3, 3, 4, 4, 5, 5, 6]
    private static let blacks: Set = [1, 3, 6, 8, 10]

    /// Both white.
    let lowest: Int
    let highest: Int

    static func isBlack(_ key: Int) -> Bool { blacks.contains(key % 12) }
    static func isC(_ key: Int) -> Bool { pitchClass(of: key) == 0 }
    /// 0 for a C to 11 for a B.
    static func pitchClass(of key: Int) -> Int { key % 12 }

    /// The range with `keys` in it: down to a C, or the piano's lowest A, and up to a white key; a key no piano has changes nothing.
    func holding(_ keys: [Int]) -> RecordingPianoRange {
        let keys = keys.filter(Self.whole.contains)
        guard let low = keys.min(), let high = keys.max() else { return self }
        return RecordingPianoRange(lowest: min(lowest, max(Self.whole.lowerBound, low - low % 12)), highest: max(highest, Self.isBlack(high) ? high + 1 : high))
    }

    var whites: [Int] { (lowest...highest).filter { !Self.isBlack($0) } }
    var blackKeys: [Int] { (lowest...highest).filter(Self.isBlack) }

    /// Where a key lies on a keyboard of `size`; a black one across the edge of two white ones.
    func frame(of key: Int, in size: CGSize) -> CGRect {
        let white = size.width / CGFloat(Self.place(highest) - Self.place(lowest) + 1)
        let left = CGFloat(Self.place(key) - Self.place(lowest)) * white
        guard Self.isBlack(key) else { return CGRect(x: left, y: 0, width: white, height: size.height) }
        let width = white * Self.black.width
        return CGRect(x: left + white - width / 2, y: 0, width: width, height: size.height * Self.black.height)
    }

    /// The white key of the octave a key is, or for a black one the white one before it: 0 for C, 6 for B.
    static func step(of key: Int) -> Int { places[key % 12] }

    private static func place(_ key: Int) -> Int { key / 12 * 7 + step(of: key) }
}
