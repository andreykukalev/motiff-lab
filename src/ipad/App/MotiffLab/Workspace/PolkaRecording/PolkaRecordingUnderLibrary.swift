import Combine

/// A recording's sound going on under the library (PolkaLibrarySound).
extension PolkaRecordingSession: PolkaLibrarySounding {
    var soundChanges: AnyPublisher<Bool, Never> { player.$state.map { $0 == .playing }.eraseToAnyPublisher() }

    func covered(byLibrary: Bool) {
        if byLibrary { left.keep() }
    }

    func pause() {
        if player.state == .playing { player.apply(.press) }
    }
}
