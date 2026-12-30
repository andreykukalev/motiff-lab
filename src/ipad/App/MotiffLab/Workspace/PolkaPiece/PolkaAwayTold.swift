import Combine
import Foundation

/// What a piece tells of itself while the panels are away (kit rules, «Сообщения (BP-08)»): what offers something unasked
/// waits for the panels (`PolkaSessionNotice.waits`), and a sound that failed is told at once, for the button that says so is not seen. A take
/// that failed is told whenever its card is not in view, the panels away or not (E-takes-7).
@MainActor
enum PolkaAwayTold {
    /// Starts following the panels, the takes and the sound for `told`, for as long as what it gives is kept.
    static func following(_ told: PolkaTold, tools: PolkaPieceTools, player: Player, text: UIText) -> Set<AnyCancellable> {
        let panels = tools.panels
        return [
            panels.$away.removeDuplicates().dropFirst().sink { told.panels(away: $0) },
            takes(tools.takes, told, text: text),
            player.$soundFailed.removeDuplicates().filter { $0 }.sink { _ in
                if panels.away { told.show(PolkaSessionNotice(text: text["polkaPiece.soundFailed"])) }
            },
        ]
    }

    /// Starts following the `takes` for `told`, of notes or of a PDF alone.
    static func takes(_ takes: PolkaTakes, _ told: PolkaTold, text: UIText) -> AnyCancellable {
        takes.$problem.compactMap { $0 }.sink { [weak takes] problem in
            if takes?.listed == false { told.show(PolkaSessionNotice(text: problem.said(text))) }
        }
    }
}
