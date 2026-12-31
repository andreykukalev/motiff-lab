import Combine
import UIKit
import WebKit

/// The score's page while its piece is aside, another piece on the screen, and as the piece comes (instruction of 30 December, part 11:
/// the sheet is there at once, and the piece comes back whole). Aside, the page is kept as it is with a picture of it; asked to `sleep`,
/// or its process ended by iPadOS, the page is emptied, and drawn again as the piece comes back: under the picture, at the place and the
/// zoom it was left at. All that is drawn on it is the controller's, which goes nowhere. A piece opened anew with a picture made ahead
/// (FirstSheets) has it over its page until it stands where it was left (`arrived`).
@MainActor
final class ScoreRest: ObservableObject {
    /// The picture over the page being drawn; nil once the page stands as it does.
    @Published private(set) var picture: (image: UIImage, size: CGSize)?
    /// The page is empty until the piece comes back.
    private(set) var asleep = false
    private weak var score: ScoreController?
    /// How the page stood as the piece went, and its picture.
    private var left: (place: ViewAnchor?, zoom: Double, left: Double)?
    private var taken: SheetPicture?
    private var taking: Task<Void, Never>?
    /// The picture stays until the piece stands where it was left, not only until its pages are drawn.
    private var awaits = false
    /// How long after the piece went its page is asked for: the way to the other piece is drawn first.
    private static let settles = Duration.seconds(1)

    func follow(_ score: ScoreController) { self.score = score }

    /// The piece comes for the first time, with a picture of its first sheet made ahead.
    func opens(with made: SheetPicture?, project: String?) {
        guard let made, let image = made.image(for: project) else { return }
        (picture, awaits) = ((image, made.size), true)
    }

    /// The piece opened anew stands where it was left.
    func arrived() {
        guard awaits else { return }
        clear()
    }

    /// The piece's screen is out of sight: how the page stands is kept, and its picture, a little later; again as another piece comes
    /// after the library, under which the page may have moved with the sound.
    func goesAside() {
        guard !asleep else { return }
        clear()
        taking?.cancel()
        taking = Task { [weak self] in
            try? await Task.sleep(for: Self.settles)
            guard !Task.isCancelled else { return }
            await self?.take()
        }
    }

    /// The page gives its memory back.
    func sleep() async {
        guard !asleep, let score, score.away else { return }
        await taking?.value
        while !score.renders.idle, score.away { try? await Task.sleep(for: .milliseconds(100)) }
        guard !asleep, score.away else { return }
        asleep = true
        score.forgetPage()
        score.webView.loadHTMLString("", baseURL: nil)
    }

    /// The page's process ended; whether the page is to be drawn again now, which it is not aside.
    func pageLost() -> Bool {
        guard let score, score.away else { return true }
        asleep = true
        return false
    }

    /// The piece comes back: an emptied page is loaded, and drawn under its picture.
    func comesBack() {
        taking?.cancel()
        taking = nil
        let kept = taken
        taken = nil
        guard asleep, let score else { return left = nil }
        asleep = false
        if let kept, let image = kept.image(for: score.piece?.own?.id) { picture = (image, kept.size) }
        score.webView.load(URLRequest(url: BundleSchemeHandler.url("Web/score.html")))
    }

    /// The pages are laid out again: they stand where they were left.
    func standsAsLeft() async {
        guard let left else { return }
        self.left = nil
        await score?.showPlace(left.place, zoom: left.zoom, left: left.left)
    }

    /// Everything is drawn on the page.
    func drawn() {
        if !awaits { clear() }
    }

    func clear() {
        awaits = false
        if picture != nil { picture = nil }
    }

    private func take() async {
        guard let score, let now = await score.viewPlace() else { return }
        let picture = await SheetPicture.taken(of: score.webView, project: score.piece?.own?.id)
        guard score.away else { return }
        (left, taken) = (now, picture)
    }
}
