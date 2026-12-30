import Foundation

/// Where the screen of an open piece stands.
enum PolkaPieceStand {
    case shown
    /// The library is over it: what sounds or is recorded goes on.
    case underLibrary
    /// Another piece is on the screen, and this one, of the stack, stays open: nothing of it sounds or is recorded.
    case aside
}

/// A piece's screen that stays built while it is out of sight, the notes', a PDF's or a recording's: all that was on it is there as it
/// comes back (instruction of 30 December, part 11, «Пьеса возвращается целиком»).
@MainActor
protocol PolkaHeldScreen: AnyObject {
    var piece: OpenPiece { get }
    /// Told as it changes, before the other piece's screen comes and after this one is back. Changes what sounds and what the page takes.
    func stands(_ now: PolkaPieceStand)
    /// Aside, its pages give their memory back; they are drawn again as it is shown.
    func sleep()
}

extension PolkaHeldScreen {
    func sleep() {}
}

/// The screens of the open pieces, by their piece: each is its own view's, which goes as the piece is closed.
@MainActor
final class PolkaHeldScreens {
    private struct Held {
        weak var screen: (any PolkaHeldScreen)?
    }

    /// How many pieces aside keep their pages drawn: the ones left last. A sheet's web view takes about 100 MB.
    static let awake = 2
    private var held: [Int32: Held] = [:]

    func add(_ screen: any PolkaHeldScreen) {
        held = held.filter { $0.value.screen != nil }
        held[screen.piece.id] = Held(screen: screen)
    }

    func screen(of piece: OpenPiece) -> (any PolkaHeldScreen)? {
        held[piece.id]?.screen
    }

    /// Of the pieces `aside`, the one left last at the end, those past `awake` give their pages' memory back.
    func sleep(_ aside: [OpenPiece], awake: Int = PolkaHeldScreens.awake) {
        for piece in aside.dropLast(awake) { screen(of: piece)?.sleep() }
    }
}
