import Foundation

/// Every take of the open piece, the newest first, and the one owner of the list: it asks the store for each change (`TakesStore`, off the main thread over
/// `TakesDesk`) and reads it anew. Nil `piece`: a view shown over the piece, which keeps no takes.
@MainActor
final class PolkaTakeList: ObservableObject {
    @Published private(set) var all: [Take] = []
    /// Each take's wave, by its id, read as its row first shows (`readWave`).
    @Published private(set) var waves: [String: RecordingWave] = [:]
    /// The piece's key in the store.
    private(set) var piece: String?
    private let store: TakesStore
    private var reading: Set<String> = []
    private var opening: Task<Void, Never>?
    /// The take deleted last.
    private var removed: Take?
    /// The highest number given here: one of a take not listed yet, or deleted since, is given to no other.
    private var given = 0

    init(store: TakesStore = .standard) { self.store = store }

    /// The number the next take gets.
    var next: Int { max(all.compactMap(\.number).max() ?? 0, given) + 1 }

    /// The takes of `piece`, with what an earlier end of the app left of one (`TakesStore.tidy`). Once.
    func open(_ piece: String?) {
        self.piece = piece
        opening = change { store, piece in store.tidy(piece, recorded: TakesRecorded.shared.contains) }
    }

    /// Waits until the piece's takes are in order: a take begun before that would be taken for one cut off.
    func opened() async { await opening?.value }

    func sound(of take: Take) -> URL? { piece.map { store.sound(of: take, in: $0) } }

    /// The take `id` is about to be recorded: where its sound goes; nil where none is kept.
    func prepare(_ id: String) -> URL? {
        guard let piece else { return nil }
        TakesRecorded.shared.begin(id)
        return store.heard(id, in: piece)
    }

    /// A take began: what it is goes beside its sound, at once and not over the desk, where the take before may still be encoded.
    func begin(_ take: Take) {
        guard let piece else { return }
        given = max(given, take.number ?? 0)
        Task.detached(priority: .userInitiated) { [store] in try? store.begin(take, in: piece) }
    }

    /// A take ended: it is listed. Nil where it could not be kept.
    func finish(_ take: Take) async -> Take? {
        guard let piece else { return nil }
        let kept = await TakesDesk.shared.run { [store] in store.finish(take, in: piece) }
        TakesRecorded.shared.end(take.id)
        await read()
        return kept
    }

    func remove(_ take: Take) {
        removed = take
        change { $0.remove(take, from: $1) }
    }

    /// The take deleted last is in the list again.
    func putBack() {
        guard let take = removed else { return }
        removed = nil
        change { $0.putBack(take, in: $1) }
    }

    func hearClick(_ heard: Bool, of take: Take) { change { $0.hearClick(heard, of: take, in: $1) } }

    /// The wave of a take whose row shows, once.
    func readWave(of take: Take) async {
        guard waves[take.id] == nil, !reading.contains(take.id), let file = sound(of: take) else { return }
        reading.insert(take.id)
        defer { reading.remove(take.id) }
        if let wave = await RecordingWave.read(file) { waves[take.id] = wave }
    }

    @discardableResult
    private func change(_ made: @escaping @Sendable (TakesStore, String) -> Void) -> Task<Void, Never>? {
        guard let piece else { return nil }
        return Task { [store] in
            await TakesDesk.shared.run { made(store, piece) }
            await read()
        }
    }

    private func read() async {
        guard let piece else { return }
        let found = await TakesDesk.shared.run { [store] in store.takes(of: piece) }
        if found != all { all = found }
    }
}
