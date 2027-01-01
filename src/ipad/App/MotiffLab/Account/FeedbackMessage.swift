import Foundation

/// A message as the server takes it (`POST /feedback`, decision record 0055; its FeedbackMessage). The server refuses a field
/// it does not know, so a file of notes or a recording has no way in.
struct FeedbackMessage: Codable, Equatable, Sendable {
    /// The server's limits, counted as it counts them, in UTF-16 units.
    static let longestText = 5000
    static let longestLine = 500
    static let largestPicture = 3 * 1024 * 1024

    let id: UUID
    let topic: FeedbackTopic
    let text: String
    let app: String
    let system: String
    let device: String
    let language: String
    let screen: String
    var better: String?
    var email: String?
    var piece: String?
    /// A JPEG.
    var screenshot: Data?

    /// The body of its request. The same message gives the same bytes, so one sent again is known for the same.
    func body() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(self)
    }

    /// The words, no longer than the server takes, never cut inside a letter.
    static func cut(_ words: String, to longest: Int) -> String {
        guard words.utf16.count > longest else { return words }
        var kept = ""
        var length = 0
        for letter in words {
            length += letter.utf16.count
            if length > longest { break }
            kept.append(letter)
        }
        return kept
    }
}
