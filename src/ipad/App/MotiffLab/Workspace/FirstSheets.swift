import UIKit

/// The first sheets of the stack's pieces with notes, drawn before they are asked for (instruction of 30 December, part 11: «Первый лист
/// пьесы стопки виден сразу, без колеса ожидания»): each piece opened ahead (PiecesAhead) is laid out once on a page under the app's own
/// view, at the place it was left at, and only the page's picture is kept, which its screen shows until its live notes stand there
/// (ScoreRest). One page, for the time the pictures are made.
@MainActor
final class FirstSheets {
    static let shared = FirstSheets()

    /// The notes' room on the screen with no panel beside them, as a piece opens in it; nil until one was on the screen.
    private(set) var room: (size: CGSize, landscape: Bool)?
    /// The room is another, and the pictures are of the one before.
    var moved: () -> Void = {}
    private var pictures: [Int32: SheetPicture] = [:]
    private var score: ScoreController?
    /// How long a page stands before its picture: its marks and the place are drawn by then.
    private static let settles = Duration.milliseconds(500)

    /// The notes were laid out in the whole room. Changes `room`, and tells `moved` of another.
    func lie(in size: CGSize, landscape: Bool) {
        guard size.width > 1, size.height > 1, room?.size != size else { return }
        room = (size, landscape)
        moved()
    }

    /// The picture for the piece's screen as it is made, which has it from here on.
    func take(_ piece: OpenPiece) -> SheetPicture? {
        pictures.removeValue(forKey: piece.id)
    }

    /// Draws the first sheet of `piece`, unless its picture is there and as the notes would show now.
    func draw(_ piece: OpenPiece) async {
        guard let room, !piece.isDocument, piece.recording == nil else { return }
        if let made = pictures[piece.id], SheetPicture.fits(made.size, in: room.size), made.image(for: piece.own?.id) != nil { return }
        pictures[piece.id] = nil
        guard let score = score ?? stage() else { return }
        score.webView.frame = CGRect(origin: .zero, size: room.size)
        score.showPageView(PageViewModel.shared.settings.shown(landscape: room.landscape, beside: false, atSight: false))
        score.show(piece)
        guard await score.whenRendered(), !Task.isCancelled else { return }
        let place = await MusicCore.run { PieceCore(piece: piece.id).send(.resume) }
        if let place = ResumePlace(answer: place) { _ = await score.arrive(at: place) }
        try? await Task.sleep(for: Self.settles)
        guard !Task.isCancelled else { return }
        pictures[piece.id] = await SheetPicture.taken(of: score.webView, project: piece.own?.id)
    }

    /// Only the pictures of `pieces` stay.
    func keep(_ pieces: Set<Int32>) {
        pictures = pictures.filter { pieces.contains($0.key) }
    }

    /// The page goes until pictures are made again.
    func end() {
        score?.webView.removeFromSuperview()
        score = nil
    }

    /// The page in the window, under everything there, where WebKit draws it and nobody sees or touches it.
    private func stage() -> ScoreController? {
        let windows = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }
        guard let window = windows.first else { return nil }
        let made = ScoreController()
        made.away = true
        made.webView.isUserInteractionEnabled = false
        made.webView.accessibilityElementsHidden = true
        window.insertSubview(made.webView, at: 0)
        score = made
        return made
    }
}
