/// A tempo of «К Элизе» and Für Elise as the shelf, the tempo's window and its ready shares say it (PolkaTempoWords): eighths a minute,
/// 144 of the piece's own (♩ = 72 in 3/8), with the share of it, «восьмая 101 в минуту, 0.7 от темпа пьесы».
struct PieceTempo: Equatable {
    static let own = PieceTempo(eighths: 144)
    /// The ready share 0.5.
    static let half = PieceTempo(eighths: 72)
    /// The ready share 0.75.
    static let threeQuarters = PieceTempo(eighths: 108)

    let eighths: Int
    /// The piece's own tempo, when the musician corrected it.
    var of = 144

    /// To hundredths, with no zero that says nothing but the one after the dot.
    var share: String {
        let hundredths = Int((Double(eighths) * 100 / Double(of)).rounded())
        let rest = hundredths % 100
        return "\(hundredths / 100)." + (rest % 10 == 0 ? "\(rest / 10)" : rest < 10 ? "0\(rest)" : "\(rest)")
    }

    var number: String { "восьмая \(eighths) в минуту" }
    var spoken: String { "\(number), \(share) от темпа пьесы" }
    /// The name of its button among the ready shares.
    var preset: String { "\(share) от темпа пьесы, восьмая \(eighths)" }
}
