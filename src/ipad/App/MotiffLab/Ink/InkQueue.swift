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

    /// Ends once every change asked for so far has finished.
    func settled() async {
        await last?.value
    }
}
