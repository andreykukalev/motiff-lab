import Combine

/// The notes' sound going on under the library (PolkaLibrarySound).
extension PolkaPieceSession: PolkaLibrarySounding {
    var soundChanges: AnyPublisher<Bool, Never> { player.$state.map { $0 == .playing }.eraseToAnyPublisher() }

    /// Under the library a take stops and the page takes no keys, which are the library's search's; the sound goes on.
    func covered(byLibrary: Bool) {
        if byLibrary { tools.takes.leave() }
        score.cover = byLibrary ? .library : nil
    }

    func pause() {
        stopSound()
    }
}
