import Foundation

/// The two parts of the assistant's panel: what the app answers itself, and the conversation with the model.
enum AssistantTab: String, Sendable {
    case ready, talk
}

/// Which part of the assistant's panel is open, and the one owner of it: «Готовые ответы» the first time in a piece, then the one
/// that was open last, kept for the piece on this iPad (`ViewStates.assistantTab`). Only the musician changes it.
@MainActor
final class AssistantTabs: ObservableObject {
    @Published private(set) var open: AssistantTab
    /// The piece's project; nil for a piece with none, whose tab lives while it is open.
    private let piece: String?
    private let defaults: UserDefaults

    init(piece: String?, defaults: UserDefaults) {
        self.piece = piece
        self.defaults = defaults
        open = piece.flatMap { ViewStates.assistantTab($0, in: defaults) }.flatMap(AssistantTab.init(rawValue:)) ?? .ready
    }

    func show(_ tab: AssistantTab) {
        open = tab
        if let piece { ViewStates.keepAssistantTab(tab.rawValue, piece, in: defaults) }
    }
}
