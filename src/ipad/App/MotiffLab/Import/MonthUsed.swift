import Foundation

/// What the scan server says where a month of Pro has too little left for what was sent (402 with the code `limit`, 0053): how much
/// is left, pages of scans and photos or minutes of recordings, and when the month begins anew. Not a lack of Pro (403) nor a busy
/// server (429): sending again changes nothing.
struct MonthUsed: Equatable, Sendable {
    /// Minutes of recordings, else pages.
    let isSound: Bool
    let left: Int
    let renews: Date?

    /// The server's answer read; nil where it says something else.
    init?(_ answer: Data) {
        guard let object = try? JSONSerialization.jsonObject(with: answer) as? [String: Any], object["code"] as? String == "limit" else { return nil }
        isSound = object["counter"] as? String == "recordingSeconds"
        let left = (object["left"] as? NSNumber)?.intValue ?? 0
        self.left = isSound ? left / 60 : left
        renews = (object["renews"] as? String).flatMap(Self.date)
    }

    /// The moment as the API writes it, with parts of a second or without.
    private static func date(_ written: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        if let date = formatter.date(from: written) { return date }
        formatter.formatOptions.insert(.withFractionalSeconds)
        return formatter.date(from: written)
    }

    /// That nothing is left, or too little, and the day there is more.
    func words(_ text: UIText) -> String {
        let said = switch (isSound, left > 0) {
        case (true, true): text.format("month.minutes.few", String(left))
        case (true, false): text["month.minutes.none"]
        case (false, true): text.format("month.pages.few", String(left))
        case (false, false): text["month.pages.none"]
        }
        return [said, renews.map { text.format("month.renews", text.day($0)) }].compactMap { $0 }.joined(separator: " ")
    }
}
