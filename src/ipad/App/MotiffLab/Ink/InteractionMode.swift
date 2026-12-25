import Foundation

/// The modes of version 0.5 (product spec
/// interaction-modes, «Правила выделения по режимам»): one group in the bar, as on the web, without Edit notes on the iPad
/// (`inBar`, #479 item 23). 2.0 has no bar: its piece screen's page is always in `select`, and whose a touch is is InputRules'.
enum InteractionMode: String, CaseIterable, Sendable {
    case navigate, select, edit, pen

    /// The key that chooses it on a keyboard, as on the web: H, S, E and P.
    var key: Character {
        switch self {
        case .navigate: "h"
        case .select: "s"
        case .edit: "e"
        case .pen: "p"
        }
    }

    /// The modes in the iPad's bar: Edit notes is not one of them, as notes are edited only in the note editor
    /// (#479 item 23). The web keeps all four.
    static let inBar: [InteractionMode] = [.navigate, .select, .pen]
}
