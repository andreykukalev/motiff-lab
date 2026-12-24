import Combine
import Foundation

/// Where the musician stopped in one recording, kept on this iPad (`ViewStates.recordingPlace`; Andrei's answer 4 of
/// 18.12): as the sound stops, soon after the cursor was put elsewhere and now and then while the recording sounds
/// (KeepingSoon), as the app is left and as the screen goes, so an app closed at any moment opens the recording there
/// (E-save-7). The one reader and writer of that place on the recording's screen; nothing is kept before the sound opened
/// (`open`), nor for one not on this iPad.
@MainActor
final class RecordingLeftPlace {
    private let project: String?
    private let original: String?
    private let player: RecordingPlayer
    private let defaults: UserDefaults
    private let soon = KeepingSoon()
    private var following: AnyCancellable?

    init(project: String?, original: String?, player: RecordingPlayer, defaults: UserDefaults) {
        self.project = project
        self.original = original
        self.player = player
        self.defaults = defaults
    }

    /// Where the musician stopped in this recording: a recording alone or one of a piece with notes, each its own; nil
    /// with none kept.
    var kept: Int? {
        guard let project, let original else { return nil }
        return ViewStates.recordingPlace(project, original, in: defaults)
    }

    /// The sound has opened: the cursor goes where the musician stopped, as the notes open at their resume point, paused;
    /// with none kept, or one at or past the recording's end (a shorter sound brought in its place), it stays at 0:00
    /// (E-recscreen-33). From here on where the cursor is is kept. Changes the player's position, and answers whether it did.
    func open() -> Bool {
        guard player.ready else { return false }
        let place = kept.flatMap { $0 > 0 && $0 < player.length ? $0 : nil }
        if let place { player.apply(.place(Double(place))) }
        soon.keep = { [weak self] in self?.keep() }
        // On the next turn, when the player has stopped where the cursor stays.
        following = player.$state.removeDuplicates().dropFirst().filter { $0 == .stopped }.receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.soon.now() }
        return place != nil
    }

    /// The cursor was put somewhere, or the sound began: kept in its time.
    func changed() {
        if following != nil { soon.changed(sounding: player.state == .playing) }
    }

    /// Writes where the cursor is; the recording heard to its end keeps its start, where it opens again (E-recscreen-33).
    /// While the recording sounds it is written again in its time: the player tells no position.
    func keep() {
        guard following != nil, let project, let original else { return }
        let heard = player.heard
        ViewStates.keepRecordingPlace(heard < player.length ? heard : 0, project, original, in: defaults)
        if player.state == .playing { changed() }
    }

    /// The screen goes, before its player stops: kept, the last of this visit.
    func leave() {
        keep()
        following = nil
        soon.stop()
    }
}
