import Combine

/// The notes' sound, and a take being recorded, going on under the library (PolkaLibrarySound).
extension PolkaPieceSession: PolkaLibrarySounding {
    var soundChanges: AnyPublisher<Bool, Never> {
        player.$state.map { $0 == .playing }.combineLatest(tools.takes.taken) { $0 || $1 }.eraseToAnyPublisher()
    }

    /// Under the library a take that is heard stops and the page takes no keys, which are the library's search's; the notes' sound and a take
    /// being recorded go on.
    func covered(byLibrary: Bool) {
        if byLibrary { tools.takes.stopPlaying() }
        score.cover = byLibrary ? .library : nil
    }

    func pause() {
        stopSound()
    }

    func plaque(open: @escaping () -> Void) -> AnyPublisher<PolkaFramePlaque?, Never> { tools.takes.plaque(text, open: open) }
    var takeFailures: AnyPublisher<String, Never> { tools.takes.failures(text) }
}

/// A PDF alone has no sound to go on, only a take being recorded.
extension PolkaPdfSession: PolkaLibrarySounding {
    var soundChanges: AnyPublisher<Bool, Never> { takes?.taken ?? Just(false).eraseToAnyPublisher() }

    func covered(byLibrary: Bool) {
        if byLibrary { takes?.stopPlaying() }
    }

    func pause() {}

    func plaque(open: @escaping () -> Void) -> AnyPublisher<PolkaFramePlaque?, Never> {
        takes?.plaque(text, open: open) ?? Just(nil).eraseToAnyPublisher()
    }

    var takeFailures: AnyPublisher<String, Never> { takes?.failures(text) ?? Empty().eraseToAnyPublisher() }
}

private extension PolkaTakes {
    /// Whether a take is counted, recorded or stands.
    var taken: AnyPublisher<Bool, Never> { run.$stage.map { $0 != .none }.removeDuplicates().eraseToAnyPublisher() }

    func failures(_ text: UIText) -> AnyPublisher<String, Never> { $problem.compactMap { $0?.said(text) }.eraseToAnyPublisher() }

    func plaque(_ text: UIText, open: @escaping () -> Void) -> AnyPublisher<PolkaFramePlaque?, Never> {
        taken.map { [weak self] on -> PolkaFramePlaque? in
            guard on, let self else { return nil }
            return PolkaFramePlaque(PolkaTakePlaque(takes: self, made: nil, text: text, open: open))
        }.eraseToAnyPublisher()
    }
}
