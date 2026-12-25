import Foundation

/// Select's «По тактам / По долям» of before v0.6.4, kept on this device under `key`: no longer read (Andrei, 19:53Z, one
/// selection on the sixteenth grid), and taken off the device once, so an iPad that chose bars keeps nothing of it.
enum SelectBy {
    static let key = "selection.byBeats"

    static func forget(_ defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: key)
    }
}

extension ScoreController {
    /// The piece's beat lines, as the screen reads them: the score is always sent them, as the one selection's edges stop
    /// on the sixteenth grid (v0.6.4, Andrei 19:53Z: no «По тактам / По долям»; the page draws the band and its beat ticks
    /// with the lines).
    func setBeatLines(_ lines: [Double]) {
        SelectBy.forget()
        pieceBeatLines = lines
        beatLines = lines
    }
}
