import Foundation

/// Which writing of a file lies on the disk: every write of a project file here puts another file in its place, so a file written by
/// anyone else since is told without reading it, its date kept or not (`PieceDetailsFile` keeps it).
struct FileStamp: Equatable, Sendable {
    private let number: Int
    private let bytes: Int
    private let modified: Date

    /// nil where there is no such file.
    init?(_ file: URL) {
        guard let found = try? FileManager.default.attributesOfItem(atPath: file.path), let number = found[.systemFileNumber] as? Int,
              let bytes = found[.size] as? Int, let modified = found[.modificationDate] as? Date else { return nil }
        self.number = number
        self.bytes = bytes
        self.modified = modified
    }
}
