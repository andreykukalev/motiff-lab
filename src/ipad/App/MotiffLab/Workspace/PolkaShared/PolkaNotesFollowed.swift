import Foundation

/// What became of the musician's work as the piece took notes in the place of others (music-core's "followed" and "otherBars").
enum PolkaNotesFollowed {
    /// «Тактов теперь 48, было 46. Перенесено по тактам: 2 закладки»; nil where the bars are as many and all stayed at them.
    static func words(_ answer: [String: Any], _ text: UIText) -> String? {
        var said: [String] = []
        if let bars = answer["otherBars"] as? [String: Any], let before = bars["before"] as? Int, let now = bars["now"] as? Int {
            said.append(text.format("polkaPiece.source.otherBars", String(now), String(before)))
        }
        if let moved = (answer["followed"] as? [String: Any])?["text"] as? String, !moved.isEmpty { said.append(moved.prefix(1).uppercased() + moved.dropFirst()) }
        return said.isEmpty ? nil : said.joined(separator: ". ")
    }
}
