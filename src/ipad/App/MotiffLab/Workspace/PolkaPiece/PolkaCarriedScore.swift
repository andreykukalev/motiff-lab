import SwiftUI

/// The score's notes as the screen's frame carries them (PolkaFrameMotion): the page itself says how it came to another room
/// (`motiff.leave` and `arrive`, ipad-page/page-motion.ts).
struct PolkaCarriedScore: PolkaCarriedNotes {
    let score: ScoreController
    /// The cursor to bring into view in the room given, asked once the notes are laid out there; nil: the notes stay at the line they have.
    var cursor: @MainActor @Sendable () -> Double? = { nil }

    var view: UIView { score.webView }

    func leave() { score.scorePage.post(.leave, [:] as [String: Any]) }

    func arrive() async -> PolkaPageMove? {
        let told = score.pageViewWanted
        let move = await arrived(more: true)
        // Beside a panel two pages side by side are one, and back: the screen wants that view as the room is another, and it is a layout of its own.
        let tick = cursor(), another = score.pageViewWanted != told
        guard another || tick != nil else {
            score.scorePage.post(.arrive, ["more": false])
            return move
        }
        if another { await score.sendPageViewNow() }
        if let tick { await score.reveal(tick) }
        return await arrived(more: false)
    }

    /// What `change` brings into view is there at once: the notes come with another view of the piece (PolkaViewCrossing), not by themselves.
    func still(_ change: () async -> Void) async {
        leave()
        await change()
        score.scorePage.post(.arrive, ["more": false])
    }

    private func arrived(more: Bool) async -> PolkaPageMove? {
        Self.move(try? await score.scorePage.call(.arrive, ["more": more]))
    }

    /// The page's answer: `scale`, `x` and `y` (page-contract.ts `PageMove`).
    nonisolated static func move(_ answer: Any?) -> PolkaPageMove? {
        guard let told = answer as? [String: Any], let scale = (told["scale"] as? NSNumber)?.doubleValue, scale > 0,
              let x = (told["x"] as? NSNumber)?.doubleValue, let y = (told["y"] as? NSNumber)?.doubleValue else { return nil }
        return PolkaPageMove(scale: scale, move: CGPoint(x: x, y: y))
    }
}
