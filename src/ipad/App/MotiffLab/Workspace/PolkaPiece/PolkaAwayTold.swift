import Combine
import Foundation

/// What a piece tells of itself while the panels are away (kit rules, «Сообщения (BP-08)»): what offers something unasked
/// waits for the panels (`PolkaSessionNotice.waits`), and a sound or a take that failed is told at once, for the panel or
/// the button that says so is not seen.
@MainActor
enum PolkaAwayTold {
    /// Starts following the panels, the takes and the sound for `told`, for as long as what it gives is kept.
    static func following(_ told: PolkaTold, tools: PolkaPieceTools, player: Player, text: UIText) -> Set<AnyCancellable> {
        let panels = tools.panels
        let fail = { (words: String) in
            if panels.away { told.show(PolkaSessionNotice(text: words)) }
        }
        return [
            panels.$away.removeDuplicates().dropFirst().sink { told.panels(away: $0) },
            tools.takes.$problem.compactMap { $0 }.sink { fail($0.said(text)) },
            player.$soundFailed.removeDuplicates().filter { $0 }.sink { _ in fail(text["polkaPiece.soundFailed"]) },
        ]
    }
}
