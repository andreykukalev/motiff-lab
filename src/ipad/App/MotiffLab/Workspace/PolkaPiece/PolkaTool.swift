import Foundation

/// One of the tools of «Инструменты», each a card of the panel (canvas TL-01), in the order the cards stand in until the musician
/// moves one. A tool of a later stage has no case.
enum PolkaTool: String, CaseIterable, Identifiable, Sendable {
    case falling, hide, takes, rhythm, chords, harmony, reading, draft, naming

    var id: Self { self }

    /// The words' key of its name.
    var title: String {
        switch self {
        case .falling: "polkaPiece.falling"
        case .hide: "polkaPiece.hidden.hide"
        case .takes: "polkaPiece.takes"
        case .rhythm: "polkaPiece.rhythm"
        case .chords: "polkaPiece.chords"
        case .harmony: "polkaPiece.harmony"
        case .reading: "polkaPiece.reading"
        case .draft: "polkaDraft.take"
        case .naming: "polkaPiece.nameOrNote"
        }
    }

    var icon: PolkaIconName {
        switch self {
        case .falling: .fall
        case .hide: .eyeoff
        case .takes: .mic
        case .rhythm: .rhythm
        case .chords: .loop
        case .harmony: .note
        case .reading: .read
        case .draft: .draft
        case .naming: .pencil
        }
    }
}

/// The order of the cards of «Инструменты» (canvas TL-01: «Порядок ваш»): one for every piece, kept on this iPad, changed by the
/// musician alone. A tool a later version adds stands after the one it follows by default.
@MainActor
final class PolkaToolOrder: ObservableObject {
    static let shared = PolkaToolOrder()
    static let key = "motiff.tools.order"

    @Published private(set) var tools: [PolkaTool]
    private let store: UserDefaults

    init(store: UserDefaults = .standard) {
        self.store = store
        tools = Self.read(store.stringArray(forKey: Self.key) ?? [])
    }

    /// Keeps `tools` as the order.
    func keep(_ tools: [PolkaTool]) {
        guard tools != self.tools else { return }
        self.tools = tools
        store.set(tools.map(\.rawValue), forKey: Self.key)
    }

    /// The order `kept` by this version or another: names it does not know are dropped, tools it did not know are put in.
    nonisolated static func read(_ kept: [String]) -> [PolkaTool] {
        var tools: [PolkaTool] = []
        for tool in kept.compactMap({ PolkaTool(rawValue: $0) }) where !tools.contains(tool) { tools.append(tool) }
        for (index, tool) in PolkaTool.allCases.enumerated() where !tools.contains(tool) {
            let before = index == 0 ? nil : tools.firstIndex(of: PolkaTool.allCases[index - 1])
            tools.insert(tool, at: before.map { $0 + 1 } ?? 0)
        }
        return tools
    }

    /// `tools` with `tool` one place up (-1) or down (+1); nil at the end of the list.
    nonisolated static func moved(_ tool: PolkaTool, by step: Int, in tools: [PolkaTool]) -> [PolkaTool]? {
        guard let at = tools.firstIndex(of: tool), tools.indices.contains(at + step) else { return nil }
        var moved = tools
        moved.swapAt(at, at + step)
        return moved
    }
}
