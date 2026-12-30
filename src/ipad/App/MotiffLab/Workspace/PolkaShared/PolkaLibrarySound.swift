import Combine
import SwiftUI

/// A piece on its screen whose sound, or a take of which, may go on under the library: the notes' session, a PDF's or a recording's.
@MainActor
protocol PolkaLibrarySounding: PolkaHeldScreen {
    /// Whether it sounds or a take of it is recorded, told as it changes.
    var soundChanges: AnyPublisher<Bool, Never> { get }
    func pause()
    /// The plaque of a take being recorded, told as it comes and goes; its name calls `open`.
    func plaque(open: @escaping () -> Void) -> AnyPublisher<PolkaFramePlaque?, Never>
    /// What went wrong with a take, in words.
    var takeFailures: AnyPublisher<String, Never> { get }
}

extension PolkaLibrarySounding {
    func plaque(open: @escaping () -> Void) -> AnyPublisher<PolkaFramePlaque?, Never> { Just(nil).eraseToAnyPublisher() }
    var takeFailures: AnyPublisher<String, Never> { Empty().eraseToAnyPublisher() }
}

/// The open piece under the library (instruction of 30 December, part 11: «Выход в библиотеку не стирает шаги отмены»): its screen stays
/// as it is, `behind`, and a tap on the piece brings it back so. What sounds goes on (kit rules, «Библиотека: плотный список», «Открытая
/// пьеса»: «уход в библиотеку звук не прерывает»), its loop and its tempo the ones that were set, and so does a take being recorded,
/// whose `plaque` the strip shows. Paused in the strip, or come to its end, it stays under the library in silence, and `ended` is told.
/// The root owns it; the screens hand it their sound through the environment (`PolkaSoundsUnderLibrary`).
@MainActor
final class PolkaLibrarySound: ObservableObject {
    /// The piece whose screen is under the library; nil while none is.
    @Published private(set) var behind: Int32?
    /// The piece the musician sees, neither under the library nor aside; nil until its screen has appeared.
    @Published private(set) var seen: Int32?
    /// The piece under the library sounds, or a take of it is recorded.
    @Published private(set) var isHeard = false
    /// Of a take of that piece being recorded; nil while none is, and with the piece's own screen in view, which shows it itself.
    @Published private(set) var plaque: PolkaFramePlaque?
    /// A take of the piece followed last failed, for the library to tell: it may be kept, or not, only after the piece is left.
    let takeFailed = PassthroughSubject<String, Never>()
    /// The piece under the library, by its id, no longer sounds.
    var ended: (Int32) -> Void = { _ in }
    /// Asked as the screen under the library is to show again: whether it may, or the root opens the piece anew in its place.
    var mayComeBack: () -> Bool = { true }
    /// The screens of the pieces open, the one on the screen and those aside.
    let screens = PolkaHeldScreens()
    private weak var source: (any PolkaLibrarySounding)?
    /// Where that screen was told to stand last.
    private var stand = PolkaPieceStand.shown
    private var sounding = false
    /// The piece followed sounds or records, on its screen or under the library.
    var sounds: Bool { sounding }
    /// The plaque there would be under the library.
    private var taken: PolkaFramePlaque?
    private var following: [AnyCancellable] = []
    private var failures: AnyCancellable?

    /// The sound of the piece whose screen has just appeared, in place of the one before.
    func follow(_ piece: any PolkaLibrarySounding) {
        screens.add(piece)
        source = piece
        stand = .shown
        seen = piece.piece.id
        sounding = false
        leaveBehind()
        failures = piece.takeFailures.sink { [takeFailed] in takeFailed.send($0) }
        following = [
            piece.plaque { [weak self] in self?.comeBack() }.sink { [weak self] now in
                guard let self else { return }
                self.taken = now
                if self.behind != nil { self.plaque = now }
            },
            piece.soundChanges.removeDuplicates().sink { [weak self] now in self?.changed(now) },
        ]
    }

    /// The library is asked for over `piece`: its screen stays under it. False for a piece whose screen has not appeared, or is not one.
    func goesUnder(_ piece: OpenPiece) -> Bool {
        guard source?.piece.id == piece.id else { return false }
        behind = piece.id
        plaque = taken
        isHeard = sounding
        Typing.shared.hide()
        tell(.underLibrary)
        return true
    }

    /// Whether `piece` is the one under the library.
    func holds(_ piece: OpenPiece?) -> Bool {
        behind != nil && behind == piece?.id
    }

    /// The piece open now, or none: one that was followed and is no longer open is let go, as a screen that goes does not
    /// always tell that its sound stopped, and one that comes may have no sound (a PDF). One that was aside is followed again, and shows.
    func opened(_ piece: OpenPiece?) {
        if source?.piece.id != piece?.id {
            source = nil
            following = []
            taken = nil
            sounding = false
            seen = nil
        }
        if behind != piece?.id { leaveBehind() }
        guard source == nil, let piece, let screen = screens.screen(of: piece) as? any PolkaLibrarySounding else { return }
        follow(screen)
        tell(.shown)
        PolkaSpeed.endOpening()
    }

    /// The piece's screen shows again.
    func comeBack() {
        guard behind != nil, mayComeBack() else { return }
        leaveBehind()
        tell(.shown)
        PolkaSpeed.endOpening()
    }

    /// Another piece takes the screen, and this one stays open behind it: its sound stops where it is, a take being recorded is kept.
    func goesAside() {
        Typing.shared.hide()
        tell(.aside)
    }

    func pause() {
        source?.pause()
    }

    private func tell(_ now: PolkaPieceStand) {
        stand = now
        seen = now == .shown ? source?.piece.id : nil
        source?.stands(now)
    }

    private func changed(_ now: Bool) {
        sounding = now
        guard let piece = behind else { return }
        if isHeard != now { isHeard = now }
        // Fallen silent as it went aside, it lies under the library no more.
        guard !now, stand == .underLibrary else { return }
        ended(piece)
        // On the next turn, when the player has stopped: the screen lies as any silent one, the metronome too.
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.behind == piece, self.stand == .underLibrary, !self.sounding else { return }
                self.tell(.underLibrary)
            }
        }
    }

    /// No piece is under the library.
    private func leaveBehind() {
        if behind != nil { behind = nil }
        if plaque != nil { plaque = nil }
        if isHeard { isHeard = false }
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

/// A screen that stands over the piece's own, of one of its recordings, its PDF or other notes: it goes out of sight with the piece, its
/// sound stopped where it is, and comes back with it.
struct PolkaGoesWithPiece: ViewModifier {
    let screen: any PolkaHeldScreen
    @Environment(\.isEnabled) private var enabled

    func body(content: Content) -> some View {
        content.onChange(of: enabled) { _, on in screen.stands(on ? .shown : .aside) }
    }
}
