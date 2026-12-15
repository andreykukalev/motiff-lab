import Foundation

// The old interface's words for «По ссылке YouTube» (v2.0 stage 0, docs/v20-kept-layer.md): it goes with `UIText`
// at the cutover, and YouTubeAudio does not read it.

extension YouTubeAudio {
    /// The way's words in Add piece (`AddPieceWay.youtube`), in Words/Internal.{en,ru}.json beside this file: the app's own
    /// word files, which tests/shared/i18n.test.mjs checks, carry nothing of a build for testing.
    static let titleKey = "youtube.title", lineKey = "youtube.line", detailKey = "youtube.detail"
    static let promptKey = "youtube.prompt", addKey = "youtube.add"

    /// The piece made of the video's sound at `link` in `text`'s language, or why there is none in its words.
    static func piece(_ link: String, text: UIText) async -> Result<URL, ProjectError> {
        await piece(link, language: text.language).mapError { $0.error(text) }
    }
}

extension YouTubeAudio.PieceFailure {
    /// The failure as the project error the old interface says (`ProjectError.message`).
    func error(_ text: UIText) -> ProjectError {
        switch self {
        case .sound(let failure): ProjectError(message: failure.words(text))
        case .piece(let failure): failure.error(text)
        }
    }
}

extension YouTubeAudio.Failure {
    func words(_ text: UIText) -> String {
        switch self {
        case .notLink: text["youtube.notLink"]
        case .noSound: text["youtube.noSound"]
        case .failed(let said): text.format("youtube.failed", said ?? text["youtube.noSound"])
        }
    }
}
