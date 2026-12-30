import Combine
import SwiftUI

/// A piece on its screen whose sound may go on under the library: the notes' session or a recording's.
@MainActor
protocol PolkaLibrarySounding: AnyObject {
    var piece: OpenPiece { get }
    /// Whether it sounds, told as it changes.
    var soundChanges: AnyPublisher<Bool, Never> { get }
    /// The library stands over the piece's screen (true), or no longer does.
    func covered(byLibrary: Bool)
    func pause()
}

/// The sound that goes on as the musician leaves a sounding piece for the library (kit rules, «Библиотека: плотный список»,
/// «Открытая пьеса»: «уход в библиотеку звук не прерывает»): the piece's screen stays open under the library, `behind`, so
/// the sound, its loop and its tempo are the ones that were set; a tap on the piece brings its screen back as it was. Once
/// it no longer sounds (paused in the strip, or come to its end) `ended` is told, and the piece is left as any other. The
/// root owns it; the screens hand it their sound through the environment (`PolkaSoundsUnderLibrary`).
@MainActor
final class PolkaLibrarySound: ObservableObject {
    /// The piece whose screen stays under the library while it sounds; nil while none does.
    @Published private(set) var behind: Int32?
    /// The piece under the library, by its id, no longer sounds.
    var ended: (Int32) -> Void = { _ in }
    private weak var source: (any PolkaLibrarySounding)?
    private var sounding = false
    private var following: AnyCancellable?

    /// The sound of the piece whose screen has just appeared, in place of the one before.
    func follow(_ piece: any PolkaLibrarySounding) {
        source = piece
        sounding = false
        behind = nil
        following = piece.soundChanges.removeDuplicates().sink { [weak self] now in self?.changed(now) }
    }

    /// Whether the sound followed is `piece`'s.
    func follows(_ piece: OpenPiece) -> Bool {
        source?.piece.id == piece.id
    }

    /// The library is asked for over `piece`: whether its screen stays under it, as it does while the piece sounds.
    func stays(_ piece: OpenPiece) -> Bool {
        guard sounding, follows(piece) else { return false }
        behind = piece.id
        source?.covered(byLibrary: true)
        return true
    }

    /// Whether `piece` is the one that sounds under the library.
    func holds(_ piece: OpenPiece?) -> Bool {
        behind != nil && behind == piece?.id
    }

    /// The piece open now, or none: one that was held and is no longer open is let go, as a screen that goes does not
    /// always tell that its sound stopped, and one that comes may have no sound (a PDF).
    func opened(_ piece: OpenPiece?) {
        if source?.piece.id != piece?.id {
            source = nil
            following = nil
            sounding = false
        }
        if behind != piece?.id { behind = nil }
    }

    /// The piece's screen shows again.
    func comeBack() {
        guard behind != nil else { return }
        behind = nil
        source?.covered(byLibrary: false)
    }

    /// Returns once every change of the piece so far is in its file.
    func keepAll() async {
        if let source { await PieceFileKeeper.shared.settled(source.piece.id) }
    }

    func pause() {
        source?.pause()
    }

    private func changed(_ now: Bool) {
        sounding = now
        guard !now, let piece = behind else { return }
        behind = nil
        ended(piece)
    }
}

extension EnvironmentValues {
    /// The library's hold of the open piece's sound; nil where no library is behind the screen.
    var librarySound: PolkaLibrarySound? {
        get { self[PolkaLibrarySoundKey.self] }
        set { self[PolkaLibrarySoundKey.self] = newValue }
    }
}

private struct PolkaLibrarySoundKey: EnvironmentKey {
    static let defaultValue: PolkaLibrarySound? = nil
}

/// Hands the screen's sound to the library behind it; nil for a recording shown over its piece's notes, which leaves for
/// them.
struct PolkaSoundsUnderLibrary: ViewModifier {
    let source: (any PolkaLibrarySounding)?
    @Environment(\.librarySound) private var sound
    /// The source is the screen's as long as it is there: `PolkaLibrarySound` holds it weakly.
    @State private var held: (any PolkaLibrarySounding)?

    func body(content: Content) -> some View {
        content.onAppear {
            guard let source else { return }
            held = source
            sound?.follow(source)
        }
    }
}
