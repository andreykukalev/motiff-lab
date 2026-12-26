import Combine
import Foundation

/// What the shelf's arrows step by over the notes, and what the piece's line shows with it: the pages, or the musician's own phrases
/// (kit rules, «Стр. | Фразы»; canvas IN-19…IN-21). It is chosen for the piece on this iPad (`ViewStates.leafing`), the pages first; with
/// no own phrases it is always the pages, and there is nothing to choose. The place, the cursor and the page in view stay as they are.
/// It says too which page each arrow brings and where in the music each page starts; the session turns them.
@MainActor
final class PolkaPieceLeafing: ObservableObject {
    enum By: String, CaseIterable, Sendable {
        case pages, phrases
    }

    /// The page an arrow brings; nil at an end.
    struct Next: Equatable {
        var back: Int?
        var forward: Int?
    }

    @Published private(set) var chosen: By
    /// Whether the musician has phrases of their own, so there is what to choose.
    @Published private(set) var choosable = false
    @Published private(set) var next = Next()
    /// Where each page of the notes starts, in ticks; empty until the page has told all of them for its layout.
    @Published private(set) var starts: [Double] = []
    private let id: String?
    private let score: ScoreController
    private let defaults: UserDefaults
    private var following: Set<AnyCancellable> = []

    init(piece: OpenPiece, score: ScoreController, defaults: UserDefaults = .standard) {
        id = piece.own?.id
        self.score = score
        self.defaults = defaults
        chosen = id.flatMap { ViewStates.leafing($0, in: defaults) }.flatMap(By.init(rawValue:)) ?? .pages
    }

    var by: By { choosable ? chosen : .pages }

    /// What follows the phrases and the pages. Once, from the owner's `wire`.
    func wire() {
        score.selectionModel.$phrases.map { $0?.units.isEmpty == false }.removeDuplicates().sink { [weak self] own in
            self?.choosable = own
        }.store(in: &following)
        score.$pages.map { Self.next(from: $0) }.removeDuplicates().sink { [weak self] next in self?.next = next }.store(in: &following)
        Publishers.CombineLatest(score.$pages.map { [$0.count, $0.layout] }.removeDuplicates(), score.$shown.removeDuplicates())
            .sink { [weak self] _ in
                // On the next turn: the sink runs before the pages' own value is set.
                Task { await self?.readStarts() }
            }.store(in: &following)
    }

    /// «Стр.» or «Фразы» pressed: kept for the piece on this iPad.
    func choose(_ by: By) {
        guard by != chosen else { return }
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        chosen = by
        if let id { ViewStates.keepLeafing(by.rawValue, id, in: defaults) }
    }

    /// The pages that come into view with `page`, as the page of the notes shows them.
    func landing(on page: Int) -> ClosedRange<Int> {
        let pages = score.pages
        return PolkaPdfSession.landing(on: page, shown: pages.first...max(pages.last, pages.first), count: pages.count)
    }

    nonisolated static func next(from pages: ScoreController.PagesInView) -> Next {
        func next(_ forward: Bool) -> Int? {
            pages.count > 0 ? PolkaPdfSession.next(forward: forward, first: pages.first, last: pages.last, count: pages.count) : nil
        }
        return Next(back: next(false), forward: next(true))
    }

    /// Where the pages start, asked of the page once for each layout. Changes `starts`,
    /// empty until then; an answer of a layout gone meanwhile is left out.
    private func readStarts() async {
        if !starts.isEmpty { starts = [] }
        let pages = score.pages
        guard score.shown, pages.count > 0 else { return }
        // The first page starts with the piece.
        var read: [Double] = [0]
        for page in 1..<pages.count {
            guard let start = await score.firstTick(onPage: page + 1) else { return }
            read.append(start)
        }
        guard score.pages.count == pages.count, score.pages.layout == pages.layout else { return }
        starts = read
    }
}
