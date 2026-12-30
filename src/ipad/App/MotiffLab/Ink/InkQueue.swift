/// Changes to the ink one after another, each once the one before has finished (BUG-05): the eraser's moves, the save
/// when it lifts, a stroke kept and Undo, so a move never meets a press half saved and Undo takes back the step just saved.
@MainActor
final class InkQueue {
    private var last: Task<Void, Never>?

    func then(_ work: @escaping @MainActor () async -> Void) {
        let before = last
        last = Task { @MainActor in
            await before?.value
            await work()
        }
    }

    /// The same, and what the change answers.
    func answer(_ work: @escaping @MainActor () async -> Bool) async -> Bool {
        let before = last
        let mine = Task { @MainActor in
            await before?.value
            return await work()
        }
        last = Task { @MainActor in _ = await mine.value }
        return await mine.value
    }

    /// Ends once every change asked for so far has finished.
    func settled() async {
        await last?.value
    }
}
