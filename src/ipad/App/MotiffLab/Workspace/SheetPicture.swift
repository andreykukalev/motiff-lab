import UIKit
import WebKit

/// A picture of the score's page as it stood, for a piece that comes to the screen before its notes are drawn: the first sheet is there
/// at once and the live page is drawn under it (ScoreRest, FirstSheets). In memory only, and packed: a sheet on the whole screen takes
/// 16 MB unpacked. It shows only at the size it was taken at and while nothing that shapes the notes is another (`Look`).
struct SheetPicture {
    /// What else shapes the notes on the page: «Вид страницы», the notes' instrument and key (`PieceChoice`) and this iPad's settings
    /// with their preset.
    private struct Look: Equatable {
        let pageView: PageViewSettings
        let choices: [Data?]
        let settings: [String: String]
        let preset: String

        @MainActor
        static func now(_ project: String?, in defaults: UserDefaults = .standard) -> Look {
            let device = DeviceSettings.shared
            let choices = project.map { [defaults.data(forKey: GuitarChoice.key($0)), defaults.data(forKey: KeyChoice.key($0))] } ?? []
            return Look(pageView: PageViewModel.shared.settings, choices: choices, settings: device.values, preset: device.preset)
        }
    }

    /// The page's size in points as it was taken.
    let size: CGSize
    private let packed: Data
    private let scale: CGFloat
    private let look: Look

    /// The page `webView` shows now, of the piece `project`; nil where it is not in a window, or WebKit gave none.
    @MainActor
    static func taken(of webView: WKWebView, project: String?) async -> SheetPicture? {
        guard webView.window != nil, webView.bounds.width > 1, webView.bounds.height > 1 else { return nil }
        let size = webView.bounds.size, look = Look.now(project)
        let configuration = WKSnapshotConfiguration()
        configuration.afterScreenUpdates = false
        guard let image = try? await webView.takeSnapshot(configuration: configuration) else { return nil }
        return await packed(image, size: size, look: look)
    }

    /// `image` of a page `size` points large, under the look of now.
    @MainActor
    static func packed(_ image: UIImage, size: CGSize, project: String?) async -> SheetPicture? {
        await packed(image, size: size, look: Look.now(project))
    }

    /// The paper round the pages is clear, so the packing keeps it so.
    private static func packed(_ image: UIImage, size: CGSize, look: Look) async -> SheetPicture? {
        let scale = image.scale
        let packed = await Task.detached(priority: .utility) { image.pngData() }.value
        return packed.map { SheetPicture(size: size, packed: $0, scale: scale, look: look) }
    }

    /// The picture for the notes of `project`; nil where they would look otherwise now.
    @MainActor
    func image(for project: String?) -> UIImage? {
        look == Look.now(project) ? UIImage(data: packed, scale: scale) : nil
    }

    /// Whether it covers a page of `size` with no jump in place or size.
    static func fits(_ size: CGSize, in room: CGSize) -> Bool {
        abs(size.width - room.width) < 1 && abs(size.height - room.height) < 1
    }
}
