import UIKit
import UniformTypeIdentifiers

/// A PDF of photographed pages made a PDF piece: opened in music-core as photos of so many pages, saved to a new project
/// file in Documents, and closed again, for the library to open as any saved piece.
enum PhotoPiece {
    static func make(pdf: Data, pages: Int, title: String, language: String) async -> Result<URL, ProjectError> {
        let fields: [String: Any] = ["language": language, "photos": max(1, pages), "now": ISO8601DateFormatter().string(from: Date())]
        let request = facadeRequest(fields)
        let fileName = title + ".pdf"
        let opened = await MusicCore.run { MusicCore.open(fileName: fileName, data: pdf, request: request) }
        guard let object = facadeObject(opened), let piece = (object["piece"] as? NSNumber)?.int32Value, piece > 0 else {
            return .failure(ProjectError.core(FacadeAnswer.message(opened), else: .noAnswer))
        }
        // Titled as music-core reads the name (`OpenPiece.title`, v1.13): a picture's file name cleaned, the photos' own as given.
        return await ProjectFiles.saveNew(piece: piece, title: OpenPiece.title(of: fileName, given: nil, own: PieceSummary(answer: opened)))
    }

    /// The pictures «Открыть файл» takes beside the files it opens (v1.1, finding 29): a JPEG or a PNG.
    static let images: [UTType] = [.jpeg, .png]

    /// Whether the file picked is one of `images`, by its name.
    static func isImage(_ url: URL) -> Bool {
        guard let type = UTType(filenameExtension: url.pathExtension.lowercased()) else { return false }
        return images.contains { type.conforms(to: $0) }
    }

    /// Why a picture made no piece (its words: ImportWords.swift): it could not be read as a picture, or the piece was not
    /// made.
    enum Failure: Error, Equatable {
        case unreadable
        case notMade(ProjectError)
    }

    /// A JPEG or PNG picked with «Открыть файл» (v1.1, finding 29) made a piece of one page, as one photo of a page is:
    /// the same PDF of images, titled by the file's name, music-core writing in `language`. The player's file is only read.
    static func make(image url: URL, language: String) async -> Result<URL, Failure> {
        await make(images: [url], language: language)
    }

    /// Pictures of a piece's pages picked together (2.0's «Фото страниц», B-26) made one piece, a page each in the order
    /// picked, titled by the first one's name; one that cannot be read as a picture makes none.
    static func make(images urls: [URL], language: String) async -> Result<URL, Failure> {
        var photos: [PhotoPage] = []
        for url in urls {
            let lent = url.startAccessingSecurityScopedResource()
            let data = try? Data(contentsOf: url)
            if lent { url.stopAccessingSecurityScopedResource() }
            guard let data, let image = UIImage(data: data), let photo = PhotoImages.jpeg(image) else {
                return .failure(.unreadable)
            }
            photos.append(PhotoPage(photo: photo))
        }
        guard let first = urls.first else { return .failure(.unreadable) }
        let pages = photos
        let pdf = await Task.detached(priority: .userInitiated) { PhotoImages.pdf(pages) }.value
        return await make(pdf: pdf, pages: pages.count, title: ProjectFiles.title(of: first.lastPathComponent), language: language)
            .mapError(Failure.notMade)
    }
}
