import SwiftUI
import WebKit

/// The notes' last picture (v1.12 switch-speed, the lead's decision 3): the score's page as the player left it for the
/// PDF, shown over the page from the first frame on the way back while the live page is drawn under it, and gone as the
/// page lands in the same place (the view kept, `ScoreWorkspace.returnToNotesView`). One picture, in memory only and
/// given back when memory runs short, of the notes that went last; shown only by the PDF's switch back to them (`expect`),
/// never where anything that shapes the notes changed meanwhile (the page's size, the theme, «Вид страницы», the Notes'
/// instrument or key chosen on the PDF, this iPad's settings; E-switch-1, E-switch-3). What is drawn over the page
/// (cards, toasts, the drawer) is not in it.
@MainActor
enum NotesPicture {
    /// A picture of the page, the notes' file it is of and what it was taken under.
    final class Kept {
        let file: URL
        let image: UIImage
        /// The page's size in points as it was taken, the only size it shows at.
        let size: CGSize
        let dark: Bool
        fileprivate let look: Look

        fileprivate init(file: URL, image: UIImage, size: CGSize, dark: Bool, look: Look) {
            self.file = file
            self.image = image
            self.size = size
            self.dark = dark
            self.look = look
        }

        /// Whether it shows over a page of `size` in this theme: the live page lands on it with no jump in place or size.
        func fits(_ size: CGSize, dark: Bool) -> Bool {
            dark == self.dark && abs(size.width - self.size.width) < 1 && abs(size.height - self.size.height) < 1
        }
    }

    /// What else shapes the notes on the page, as this iPad keeps it: «Вид страницы» and concert mode, the Notes'
    /// instrument and key (`PieceChoice`), which the PDF's «Инструмент» and «Тональность» may change before it opens them, and this iPad's
    /// settings and their preset (even bars, the layers, the hand, the guitar's…), which the PDF's Settings may change.
    fileprivate struct Look: Equatable {
        let pageView: PageViewSettings
        let concertLeft: Bool
        let choices: [Data?]
        let settings: [String: String]
        let preset: String

        @MainActor static func now(_ project: String?, in defaults: UserDefaults = .standard) -> Look {
            let views = PageViewModel.shared
            let device = DeviceSettings.shared
            let choices = project.map { [defaults.data(forKey: GuitarChoice.key($0)), defaults.data(forKey: KeyChoice.key($0))] } ?? []
            return Look(pageView: views.settings, concertLeft: views.concertLeft, choices: choices, settings: device.values, preset: device.preset)
        }
    }

    private static let kept = NSCache<NSString, Kept>()
    private static let key: NSString = "notes"
    /// The notes' file the PDF's switch is opening now: only then is the picture shown (`take`).
    private static var expected: URL?
    /// Counts the pictures asked and the ones forgotten: a picture that comes after a later one was asked, or after it was
    /// forgotten, is not kept.
    private static var asked = 0

    /// Asks WebKit for the page `webView` shows now, of the notes in `file`, as they go to their PDF, and keeps it once it
    /// comes; the picture before goes. Not waited for: the switch goes on at once (run 47620071158: waiting for it held
    /// the way to the PDF ~0.5 s). Taken from what is on screen (`afterScreenUpdates` false): nothing changed on the page
    /// since it was drawn, and WebKit does not wait for its next frame.
    static func keep(of webView: WKWebView, file: URL?, project: String?, dark: Bool) {
        forget()
        guard let file, webView.window != nil, webView.bounds.width > 1, webView.bounds.height > 1 else { return }
        let size = webView.bounds.size
        // The look as the notes leave, not as it is when the picture comes.
        let look = Look.now(project)
        let ask = asked
        let configuration = WKSnapshotConfiguration()
        configuration.afterScreenUpdates = false
        // Off the switch's way: `snapped` after `snap` shows how long WebKit took (SwitchUITests logs it).
        ProbeCounts.shared.mark("snap")
        webView.takeSnapshot(with: configuration) { image, _ in
            ProbeCounts.shared.mark(image == nil ? "snapfailed" : "snapped")
            // WebKit answers on the main thread.
            MainActor.assumeIsolated {
                guard let image, ask == asked else { return }
                keep(image, size: size, file: file, look: look, dark: dark)
            }
        }
    }

    /// Keeps `image`, a page `size` points large of the notes in `file`, under the look of now.
    static func keep(_ image: UIImage, size: CGSize, file: URL, project: String?, dark: Bool) {
        keep(image, size: size, file: file, look: Look.now(project), dark: dark)
    }

    private static func keep(_ image: UIImage, size: CGSize, file: URL, look: Look, dark: Bool) {
        kept.setObject(Kept(file: file, image: image, size: size, dark: dark, look: look), forKey: key)
    }

    /// The PDF's switch opens the notes in `file` now: their picture may show as their screen is made.
    static func expect(_ file: URL) {
        expected = file.standardizedFileURL
    }

    /// The picture for the notes' screen made now for `piece`: only coming back to the view kept by the PDF's switch, of
    /// the same file, and under the same look; else nil. Either way it is given once: the next screen starts without one.
    static func take(for piece: OpenPiece) -> Kept? {
        defer { forget() }
        guard piece.landing == .kept, let file = piece.file?.standardizedFileURL, file == expected,
              let picture = kept.object(forKey: key), picture.file.standardizedFileURL == file,
              picture.look == Look.now(piece.own?.id) else { return nil }
        return picture
    }

    /// No picture is kept or expected any more, nor kept when one asked before comes.
    static func forget() {
        kept.removeAllObjects()
        expected = nil
        asked += 1
    }
}

/// The notes' last picture over the score's page while the page is held out of sight (`ScoreController.picture`), where
/// it fits the page; it fades as the page lands. It never takes a touch: before the page lands nothing under it acts, and
/// from then the page takes them (E-switch-2).
struct NotesPictureView: View {
    let picture: NotesPicture.Kept?
    let dark: Bool
    /// Whether the picture shows, decided on the page's first frame with a size: a page that comes to the picture's size
    /// only later (the assistant's panel making room) never shows it mid-way; false for good once the page no longer fits.
    @State private var shows: Bool?

    var body: some View {
        GeometryReader { page in
            let fits = picture?.fits(page.size, dark: dark) ?? false
            Color.clear
                .overlay {
                    if let picture, fits, shows == true {
                        Image(uiImage: picture.image)
                            .resizable()
                            .transition(.opacity)
                            .onAppear { ProbeCounts.shared.mark("picture") }
                    }
                }
                .onChange(of: page.size, initial: true) { _, size in
                    if shows == nil, size.width > 1, size.height > 1 { shows = picture?.fits(size, dark: dark) ?? false }
                }
                .onChange(of: fits) { _, now in
                    if !now { shows = false }
                }
        }
        .animation(.ds("t-fast"), value: picture == nil)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
