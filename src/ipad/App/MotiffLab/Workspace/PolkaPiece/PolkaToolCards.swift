import Combine
import Foundation

/// Which cards of «Инструменты» are open, while the piece is (kit rules 30.12, «Карточка инструмента»): those the musician opened and
/// those whose tool acts, several at once. A card that acts is open whatever is touched, and folds by itself as its tool is turned
/// off; the takes' stays, with the take just made. What a tool does is its own model's, told here (`follow`). One for the notes'
/// screen and one for a piece that is only a PDF.
@MainActor
final class PolkaToolCards: ObservableObject {
    @Published private(set) var opened: Set<PolkaTool> = []
    @Published private(set) var acting: Set<PolkaTool> = []
    /// The part of «Помощь в чтении» its card shows.
    @Published var help = ReadingHelp.names
    /// The card asked for from outside the panel, to be brought into view.
    @Published private(set) var wanted: PolkaTool?
    /// Counts the times the panel came back from behind the notes by its button: its list looks for a card that acts anew.
    @Published private(set) var openings = 0
    /// The rhythm of a place sounds alone: it has nothing to sound without one, the count over the notes has.
    @Published private(set) var rhythmSounds = false
    private var following: Set<AnyCancellable> = []

    var expanded: Set<PolkaTool> { opened.union(acting) }

    /// The open tools that work in a place, and so take the line with the cursor where none is chosen (PolkaToolsLine).
    var aboutPlace: Set<PolkaTool> {
        expanded.filter { tool in
            switch tool {
            case .rhythm, .chords, .draft, .naming: true
            case .reading: help == .signs
            case .falling, .hide, .takes, .harmony: false
            }
        }
    }

    /// The card of `tool` acts while `acts` says so.
    func follow(_ tool: PolkaTool, _ acts: AnyPublisher<Bool, Never>) {
        acts.removeDuplicates().sink { [weak self] in self?.turned(tool, on: $0) }.store(in: &following)
    }

    /// Follows the takes of `takes`: one is counted or recorded. Once, from the screen of a piece that is only a PDF.
    func follow(_ takes: PolkaTakes) {
        guard following.isEmpty else { return }
        follow(.takes, takes.run.$stage.map { $0 != .none }.eraseToAnyPublisher())
    }

    /// Follows the tools of an open piece. Once, from PolkaToolsGoOn.
    func follow(_ tools: PolkaPieceTools, reading: ReadingHelpModel) {
        guard following.isEmpty else { return }
        follow(tools.takes)
        follow(.hide, tools.hiding.closed.$span.combineLatest(tools.hiding.closed.$opened).map { $0 != nil && !$1 }.eraseToAnyPublisher())
        tools.rhythm.$alone.removeDuplicates().assign(to: &$rhythmSounds)
        follow(.rhythm, tools.rhythm.$alone.combineLatest(tools.rhythm.$counting).map { $0 || $1 }.eraseToAnyPublisher())
        follow(.chords, tools.chords.$on.eraseToAnyPublisher())
        follow(.reading, reading.$namesOn.combineLatest(reading.$fingersOn).map { $0 || $1 }.eraseToAnyPublisher())
    }

    private func turned(_ tool: PolkaTool, on: Bool) {
        guard on != acting.contains(tool) else { return }
        if on {
            acting.insert(tool)
        } else {
            acting.remove(tool)
            if tool == .takes { opened.insert(tool) } else { opened.remove(tool) }
        }
    }

    /// A card's header touched: it unfolds or folds; one that acts does nothing.
    func press(_ tool: PolkaTool) {
        guard !acting.contains(tool) else { return }
        if opened.contains(tool) { opened.remove(tool) } else { opened.insert(tool) }
    }

    /// The card of `tool` opens, and is brought into view.
    func show(_ tool: PolkaTool) {
        opened.insert(tool)
        wanted = tool
    }

    /// The panel, a window left behind the notes, is opened again by its button.
    func reopened() { openings += 1 }

    /// `wanted` is in view.
    func shown() {
        if wanted != nil { wanted = nil }
    }
}
