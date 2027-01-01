import Foundation

/// Why a call on a package gave nothing (docs/package-file.md, "The calls"); the library is as it was.
enum PackageFailure: Error, Equatable, Sendable {
    /// Another kind of file.
    case notAPackage
    case damaged
    /// A later version of the app made it, `app`.
    case newer(app: String?)
    /// The musician stopped it.
    case stopped
    /// A file could not be read or written: no space, or it is gone.
    case files(message: String?)
    case failed(message: String?)

    /// The refusal an answer is; nil for an answer.
    init?(answer: String) {
        guard let object = facadeObject(answer) else { self = .failed(message: nil); return }
        guard let code = object["error"] as? String else { return nil }
        let message = object["message"] as? String
        switch code {
        case "notAPackage": self = .notAPackage
        case "damaged": self = .damaged
        case "newer": self = .newer(app: object["app"] as? String)
        case "stopped": self = .stopped
        case "files": self = .files(message: message)
        default: self = .failed(message: message)
        }
    }
}

/// What is in a package (`package.make`, `package.look`).
struct PackageContents: Decodable, Equatable, Sendable {
    struct Piece: Decodable, Equatable, Sendable {
        let title: String
        let composer: String?
        let notes: Bool
        /// The sender's marks came with it.
        let marks: Bool
        /// Its files, by their fingerprints in `PackageContents.files`.
        let files: [String]
        /// The id of the library's piece it is; nil for a new one.
        let here: String?
    }

    struct File: Decodable, Equatable, Sendable {
        let sha256: String
        let bytes: Int64
        let kind: String
        let name: String
    }

    /// The version of the app that made it.
    let app: String
    /// When, ISO 8601.
    let createdAt: String
    /// "another" for another musician, "self" for the musician's own other iPad.
    let `for`: String
    let playlist: String?
    let signature: String?
    let pieces: [Piece]
    let files: [File]
    /// The ids of the library's pieces the musician's own package has missing files for; nil when there are none.
    let fills: [String]?
}

/// A package's pieces made ready in a folder, to be put into the library (`package.add`).
struct PackageReady: Decodable, Equatable, Sendable {
    struct Piece: Decodable, Equatable, Sendable {
        let id: String
        let new: Bool
        let title: String
        /// The project file to save; nil when the piece here does not change.
        let file: String?
        /// The sender's marks that came, to take back (`package.unmark`).
        let layer: String?
        let sounds: [Sound]
    }

    struct Sound: Decodable, Equatable, Sendable {
        /// The original whose sound it is.
        let original: String
        let file: String
        /// The sender's name of the file.
        let name: String
    }

    let playlist: String?
    /// In the package's order; after them the pieces here that get files they missed.
    let pieces: [Piece]
}

/// The project files without a package's marks (`package.unmark`), in the order asked; nil where there were none.
struct PackageUnmarked: Decodable, Equatable, Sendable {
    let files: [String?]
}
