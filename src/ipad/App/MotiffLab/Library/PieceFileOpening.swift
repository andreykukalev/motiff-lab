import Foundation

/// A project file of the folder opened as a piece, for the library's screen and before it is asked for (PiecesAhead). Off the main thread.
enum PieceFileOpening {
    enum Failure: Error {
        /// Only a PDF that is not in the file (version 0.5) and could not be read where this iPad links it.
        case away(AwayReason)
        case problem(LibraryProblem)
    }

    /// Titled as the musician titled it in the library, if they did.
    static func open(_ url: URL, _ summary: PieceSummary?, language: String) async -> Result<OpenPiece, Failure> {
        if let summary, AwayPdf.isAway(summary) {
            switch await AwayPdf.read(url, summary) {
            case .success(let found): return await open(url, found, title: summary.playersTitle, language: language)
            case .failure(let reason): return .failure(.away(reason))
            }
        }
        do {
            let data = try Data(contentsOf: url)
            return await OpenPiece.open(fileName: url.lastPathComponent, data: data, language: language, title: summary?.playersTitle).mapError { .problem(.opening($0)) }
        } catch {
            return .failure(.problem(.said(error.localizedDescription)))
        }
    }

    /// A piece that is only a PDF, with its PDF found where it lies; saved to its own file, which never takes a linked PDF's bytes.
    static func open(_ url: URL, _ found: AwayFound, title: String?, language: String) async -> Result<OpenPiece, Failure> {
        await OpenPiece.open(fileName: url.lastPathComponent, data: Data(found.project.utf8), language: language, title: title, pdf: found.data)
            .mapError { .problem(.opening($0)) }
    }
}
