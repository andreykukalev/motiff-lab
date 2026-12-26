import Foundation

/// The last stroke of the stylus on this iPad and the step it came to, for «О приложении»: no test has a real stylus, and
/// #1381 broke twice where only one shows it. When and which step, never the piece, the place or the drawing; it stays on the iPad.
struct LastStroke: Codable, Equatable {
    /// How far a stroke came, from the stylus on the sheet to a line to be seen on the page.
    enum Step: String, Codable, CaseIterable {
        /// It is being written, or its end never came.
        case began
        /// The iPad took the touch back before there was a line.
        case letGo
        /// It pressed a sign of the page, and leaves nothing.
        case sign
        /// The tool in hand by then writes no strokes.
        case noTool
        /// No bar was found to keep it against.
        case noBar
        /// music-core did not take it.
        case refused
        /// Kept, and not to be seen on the page.
        case hidden
        /// Kept, and to be seen.
        case shown

        /// The musician drew a line and it is gone, which they are told.
        var isLost: Bool { self == .noBar || self == .refused }
    }

    static let key = "motiff.stylus.last"
    private(set) var step = Step.began
    let at: Date

    init(at: Date = Date()) {
        self.at = at
    }

    static var saved: LastStroke? {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(LastStroke.self, from: $0) }
    }

    /// The stroke came to `step`: kept on the iPad, unless a later one began since.
    func came(to step: Step) {
        if let saved = Self.saved, saved.at > at { return }
        var now = self
        now.step = step
        UserDefaults.standard.set(try? JSONEncoder().encode(now), forKey: Self.key)
    }
}
