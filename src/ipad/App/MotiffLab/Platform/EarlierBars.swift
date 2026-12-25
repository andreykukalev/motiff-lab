import Foundation

/// The numbers the piece's bars had before 1.28, when a bar printed longer than its time signature was counted as two or
/// three (`bars.earlier`; decision record 0047 section 8): the printed bar each number of then was a part of.
struct EarlierBars: Decodable, Equatable, Sendable {
    /// The printed bar an earlier one was a part of, and the first and last of that bar's beats it held.
    struct Part: Decodable, Equatable, Sendable {
        var bar: Int
        var from: Int
        var to: Int
    }

    /// The number of the piece's first bar.
    var first: Int
    /// Each earlier bar from the first on; empty when every number is as it was.
    var bars: [Part]

    /// Whether the earlier bar `number` ended where its printed bar does.
    func isLast(_ number: Int) -> Bool {
        let next = number - first + 1
        return !bars.indices.contains(next) || bars[next].bar != bars[next - 1].bar
    }

    func part(_ number: Int) -> Part? {
        bars.indices.contains(number - first) ? bars[number - first] : nil
    }
}
