import Foundation

/// What adding a package did, for the library to show and to take back («Отменить»).
struct PackageAdded: Equatable, Sendable {
    struct Piece: Equatable, Sendable {
        let id: String
        let title: String
        let file: URL
        let isNew: Bool
        /// The sender's marks that came to it; nil when none did.
        let layer: String?
    }

    /// In the package's order.
    let pieces: [Piece]
    /// The playlist of the package's pieces in the sender's order; nil for a package with none, and when it could not be made.
    let playlist: String?
    /// Whether that playlist was made now, or was here already with the same pieces.
    let isPlaylistNew: Bool
}

/// Pieces that came in a package put into the library (decision record 0051; docs/package-file.md): what is in it, the
/// pieces added, and taken back. music-core makes everything ready in a folder aside (`PackageCore`), and only then is it put
/// in its place here, so a package that is damaged, does not fit or is stopped leaves the library as it was. The one writer
/// of a package's project files and sounds.
@MainActor
struct PackageArrivals {
    let library: LibraryModel
    /// Where the recordings' sounds are kept.
    var sounds: URL = OriginalSounds.root
    /// What is known of the pieces' online copies.
    var records: URL = SyncRecords.url

    /// What is in the package, each piece that is here already told by its id.
    func contents(of package: URL) async -> Result<PackageContents, PackageFailure> {
        await lent(package) {
            await PackageCore.call(.look, ["file": package.path, "library": rows], as: PackageContents.self)
        }
    }

    /// The package's pieces added. Those that are here stay as they are, with the sender's marks beside; with `copies` they are
    /// added once more. The files of `leaving`, by their fingerprints, do not come («Добавить без записей»).
    func add(
        _ package: URL, _ contents: PackageContents, copies: Bool = false, leaving: Set<String> = [],
        progress: @escaping @Sendable (PackageProgress) -> Void = { _ in }
    ) async -> Result<PackageAdded, PackageFailure> {
        await closeOpen(among: contents.pieces.compactMap(\.here) + (contents.fills ?? []))
        return await lent(package) {
            // A piece here that a sync pass wrote meanwhile is read again, so nothing of it is lost.
            for _ in 0..<3 {
                let aside = FileManager.default.temporaryDirectory.appendingPathComponent("package-\(UUID().uuidString)", isDirectory: true)
                defer { try? FileManager.default.removeItem(at: aside) }
                do {
                    try FileManager.default.createDirectory(at: aside, withIntermediateDirectories: true)
                } catch {
                    return .failure(.files(message: error.localizedDescription))
                }
                let before = stamps
                let fields: [String: Any] = ["file": package.path, "library": rows, "folder": aside.path, "copies": copies, "leave": leaving.sorted()]
                switch await PackageCore.call(.add, fields, as: PackageReady.self, progress: progress) {
                case .failure(let why): return .failure(why)
                case .success(let ready):
                    guard ready.pieces.allSatisfy({ $0.new || stamps[$0.id] == before[$0.id] }) else { continue }
                    return await put(ready)
                }
            }
            return .failure(.failed(message: nil))
        }
    }

    /// The library as it was before the package: its new pieces go, with their sounds and their online copies, the playlist made
    /// for them goes, and the sender's marks go from the pieces that were here. What the musician did in those since stays, and so do
    /// the files of their own that came to the pieces here.
    func takeBack(_ added: PackageAdded) async {
        await closeOpen(among: added.pieces.map(\.id))
        if let playlist = added.playlist, added.isPlaylistNew { _ = await library.deletePlaylist(playlist) }
        for piece in added.pieces where piece.isNew {
            await library.delete(piece.file)
            guard !FileManager.default.fileExists(atPath: piece.file.path) else { continue }
            try? FileManager.default.removeItem(at: OriginalSounds.folder(project: piece.id, in: sounds))
            CloudSync.markDeletedHere(piece.id, recordsURL: records)
        }
        for piece in added.pieces where !piece.isNew {
            if let layer = piece.layer { await unmark(piece.file, layer) }
        }
        await library.reload()
    }

    /// One sender's marks taken off a piece («Убрать пометки»); false when its file could not be changed.
    @discardableResult
    func unmark(_ file: URL, _ layer: String) async -> Bool {
        let aside = FileManager.default.temporaryDirectory.appendingPathComponent("package-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: aside) }
        for _ in 0..<3 {
            try? FileManager.default.createDirectory(at: aside, withIntermediateDirectories: true)
            let before = FileStamp(file)
            let fields: [String: Any] = ["folder": aside.path, "pieces": [["file": file.path, "layer": layer]]]
            guard case .success(let without) = await PackageCore.call(.unmark, fields, as: PackageUnmarked.self) else { return false }
            guard FileStamp(file) == before else { continue }
            guard let changed = without.files.first ?? nil else { return true }
            return (try? write(changed, over: file)) != nil
        }
        return false
    }
}

extension PackageArrivals {
    /// The library's pieces as music-core finds a package's among them.
    private var rows: [[String: Any]] {
        library.summaries.compactMap { file, summary -> [String: Any]? in
            guard let id = summary.id else { return nil }
            let missing = PackageItem(file, summary, sounds: sounds)?.parts.filter { $0.place == .missing }.compactMap(\.sha256) ?? []
            return ["id": id, "file": file.path, "keys": summary.pieceKeys, "missing": missing]
        }
    }

    /// Which writing of each piece's file lies here.
    private var stamps: [String: FileStamp] {
        Dictionary(library.summaries.compactMap { file, summary -> (String, FileStamp)? in
            guard let id = summary.id, let stamp = FileStamp(file) else { return nil }
            return (id, stamp)
        }, uniquingKeysWith: { first, _ in first })
    }

    /// The piece on the screen, or sounding under the library, is closed with all of it in its file when it is one of `pieces`.
    private func closeOpen(among pieces: [String]) async {
        guard let file = library.held.inUse(library.piece), let id = library.summaries[file]?.id, pieces.contains(id) else { return }
        await library.closeInUse()
    }

    /// `work` while the app may read the file another app lent it.
    private func lent<T>(_ file: URL, _ work: () async -> T) async -> T {
        let lent = file.startAccessingSecurityScopedResource()
        defer { if lent { file.stopAccessingSecurityScopedResource() } }
        return await work()
    }

    /// Everything made ready put in its place; one that cannot be takes back those before it.
    private func put(_ ready: PackageReady) async -> Result<PackageAdded, PackageFailure> {
        let here = Dictionary(library.summaries.compactMap { file, summary in summary.id.map { ($0, file) } }, uniquingKeysWith: { first, _ in first })
        var pieces: [PackageAdded.Piece] = []
        do {
            for piece in ready.pieces {
                guard let file = try piece.new ? placed(piece) : here[piece.id] else { continue }
                if !piece.new {
                    try keepSounds(piece)
                    if let changed = piece.file { try write(changed, over: file) }
                }
                pieces.append(.init(id: piece.id, title: piece.title, file: file, isNew: piece.new, layer: piece.layer))
            }
        } catch {
            await takeBack(PackageAdded(pieces: pieces, playlist: nil, isPlaylistNew: false))
            return .failure(.files(message: error.localizedDescription))
        }
        await library.reload()
        let shown = await playlist(ready.playlist, of: pieces.map(\.id))
        return .success(PackageAdded(pieces: pieces, playlist: shown?.id, isPlaylistNew: shown?.isNew ?? false))
    }

    /// A new piece's sounds, then its project file, moved where the library keeps them.
    private func placed(_ piece: PackageReady.Piece) throws -> URL? {
        guard let ready = piece.file else { return nil }
        do {
            try keepSounds(piece)
            let file = ProjectFiles.newURL(for: piece.title, in: library.playlistsRecord.url.deletingLastPathComponent())
            try FileManager.default.moveItem(at: URL(fileURLWithPath: ready), to: file)
            return file
        } catch {
            try? FileManager.default.removeItem(at: OriginalSounds.folder(project: piece.id, in: sounds))
            throw error
        }
    }

    /// The piece's sounds that came, moved where the library keeps them; one that is here stays.
    private func keepSounds(_ piece: PackageReady.Piece) throws {
        let kept = OriginalSounds.folder(project: piece.id, in: sounds)
        for sound in piece.sounds where OriginalSounds.file(project: piece.id, original: sound.original, in: sounds) == nil {
            try FileManager.default.createDirectory(at: kept, withIntermediateDirectories: true)
            let type = URL(fileURLWithPath: sound.name).pathExtension.lowercased()
            let place = kept.appendingPathComponent(OriginalSounds.safe(sound.original)).appendingPathExtension(type.isEmpty ? "m4a" : type)
            try FileManager.default.moveItem(at: URL(fileURLWithPath: sound.file), to: place)
        }
    }

    /// A project file made ready written over the one here, its date kept.
    private func write(_ ready: String, over file: URL) throws {
        try PieceDetailsFile.write(String(contentsOfFile: ready, encoding: .utf8), to: file)
    }

    /// The package's playlist, its pieces in the sender's order: the one here when it is the same, else a new one, numbered when
    /// its name is taken.
    private func playlist(_ name: String?, of pieces: [String]) async -> (id: String, isNew: Bool)? {
        guard let name, library.playlistsEditable else { return nil }
        var seen = Set<String>()
        let ordered = pieces.filter { seen.insert($0).inserted }
        if let same = library.shelfPlaylists.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame && $0.pieces == ordered }) {
            return (same.id, false)
        }
        for number in 1...100 {
            let made = await library.edit(.playlistsCreate, ["name": number == 1 ? name : "\(name) \(number)", "pieces": ordered])
            switch made {
            case .done(_, let id): return id.map { ($0, true) }
            case .taken: continue
            case .failed: return nil
            }
        }
        return nil
    }
}

extension PackageContents {
    /// The recordings in it, by their fingerprints: what «Добавить без записей» leaves.
    var recordings: Set<String> {
        Set(files.filter { $0.kind == "audio" }.map(\.sha256))
    }

    /// How many bytes adding it takes here at most: the files of the pieces that come, each piece with a PDF of its own in its
    /// project file, as text a third longer.
    func room(copies: Bool = false, leaving: Set<String> = []) -> Int64 {
        let sizes = Dictionary(files.map { ($0.sha256, $0.kind == "audio" ? $0.bytes : $0.bytes * 4 / 3) }, uniquingKeysWith: { first, _ in first })
        return pieces.filter { copies || $0.here == nil }
            .flatMap { $0.files.filter { !leaving.contains($0) } }
            .reduce(0) { $0 + (sizes[$1] ?? 0) }
    }
}
