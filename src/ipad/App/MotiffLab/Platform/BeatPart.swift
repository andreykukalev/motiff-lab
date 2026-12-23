/// The part of a beat a position between two beats lies after, as it is written and said (behaviour «Полка», edges of a
/// place): «4.2½» is the second sixteenth of beat 2 in 3/8. The table is tests/contracts/bar-text.json's "fractions".
enum BeatPart: String, CaseIterable, Sendable {
    case eighth, sixth, quarter, third, threeEighths, half, fiveEighths, twoThirds, threeQuarters, fiveSixths, sevenEighths

    /// How many of how many parts lie before the position, and the sign.
    private var share: (of: Double, count: Double, sign: String) {
        switch self {
        case .eighth: (1, 8, "⅛")
        case .sixth: (1, 6, "⅙")
        case .quarter: (1, 4, "¼")
        case .third: (1, 3, "⅓")
        case .threeEighths: (3, 8, "⅜")
        case .half: (1, 2, "½")
        case .fiveEighths: (5, 8, "⅝")
        case .twoThirds: (2, 3, "⅔")
        case .threeQuarters: (3, 4, "¾")
        case .fiveSixths: (5, 6, "⅚")
        case .sevenEighths: (7, 8, "⅞")
        }
    }

    var sign: String { share.sign }

    /// The part written by `sign`; nil for none.
    init?(sign: String?) {
        guard let part = Self.allCases.first(where: { $0.sign == sign }) else { return nil }
        self = part
    }

    /// The part of a beat of `beat` ticks that has passed after `ticks`: the exact one, else the nearest inside the beat (a
    /// recording's notes lie off the grid, E-edge-3); nil on the beat itself.
    static func passed(_ ticks: Double, of beat: Double) -> BeatPart? {
        guard ticks > 0 else { return nil }
        // Whole numbers: every part's count divides 24. Of two as near, the lesser, as in the other copies.
        func away(_ part: BeatPart) -> Double {
            abs(ticks * part.share.count - part.share.of * beat) * (24 / part.share.count)
        }
        return allCases.min { away($0) < away($1) }
    }

    /// How many ticks of a beat of `beat` ticks have passed.
    func ticks(of beat: Double) -> Double {
        (share.of * beat / share.count).rounded(.down)
    }

    /// «с половиной», after the beat's number.
    func words(_ text: UIText) -> String {
        text["beatPart.\(rawValue)"]
    }
}
