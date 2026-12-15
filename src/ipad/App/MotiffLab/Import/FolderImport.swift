import Combine
import Foundation

/// «Импорт папки» in the library (version 0.5): the folders the player imported, the review of one («Что нашлось» or
/// «Проверить папку»), whether iOS still lets the app into each, and «Держать на этом iPad» for a playlist. Only reads the
/// player's folders.
@MainActor
final class FolderImportModel: ObservableObject {
    @Published private(set) var folders: [ImportFolder] = []
    /// The playlists kept on this iPad, and the one whose copies are being read now with how many of how many.
    @Published private(set) var kept: Set<String> = []
    @Published private(set) var keeping: (playlist: String, done: Int, of: Int)?
    var root = ImportFolders.root
    var links = OriginalLinks.folder

    func load() {
        folders = ImportFolders.load(in: root)
        kept = KeptCopies.playlists(in: root)
    }

    /// Whether iOS still opens each folder's bookmark, written on the folder for the menu to say (a lost Google Drive
    /// folder is said, never silently left).
    func checkAccess() async {
        let root = root
        await Task.detached(priority: .utility) {
            for folder in ImportFolders.load(in: root) {
                let opened = FolderAccess.open(folder)
                if opened.folder != folder { ImportFolders.keep(opened.folder, in: root) }
            }
        }.value
        load()
    }

    /// A folder picked in Files: kept with its bookmark, then looked through. A folder picked before (or picked again for
    /// one iOS no longer opened) is checked rather than imported twice. When the bookmark does not open again at once, the
    /// pieces can only be copies on the iPad, and the review says so.
    func picked(_ url: URL, pieces: [URL: PieceSummary], replacing: ImportFolder? = nil) -> FolderReview {
        let lent = url.startAccessingSecurityScopedResource()
        defer { if lent { url.stopAccessingSecurityScopedResource() } }
        let earlier = replacing ?? same(as: url)
        var folder = earlier ?? ImportFolder(id: UUID().uuidString, name: url.lastPathComponent, provider: ImportFolders.provider(of: url), bookmark: Data(), addedAt: Date())
        folder.bookmark = (try? FolderAccess.bookmark(of: url)) ?? Data()
        folder.name = url.lastPathComponent
        let opened = FolderAccess.open(folder)
        folder = opened.folder
        if opened.url == nil && folder.problem == nil { folder.problem = .lost }
        ImportFolders.keep(folder, in: root)
        LentFolders.shared.hold(url, for: folder.id)
        load()
        return FolderReview(folder: folder, mode: earlier == nil ? .first : .recheck, linkable: opened.url != nil, pieces: pieces, root: root, links: links)
    }

    /// «Проверить папку»: the folder read again, from the library's menu or from a piece whose file was not found; or the
    /// folder to pick again in Files because iOS no longer lets the app into it.
    func recheck(_ folder: ImportFolder, pieces: [URL: PieceSummary], target: URL? = nil) -> FolderRecheck {
        let opened = FolderAccess.open(folder)
        if opened.folder != folder { ImportFolders.keep(opened.folder, in: root) }
        load()
        let linkable = opened.url != nil
        guard linkable || LentFolders.shared.url(folder.id) != nil else { return .lost(opened.folder) }
        return .review(FolderReview(folder: opened.folder, mode: .recheck, linkable: linkable, pieces: pieces, target: target, root: root, links: links))
    }

    /// The folder a piece's PDF came from on this iPad, for «Проверить папку» from that piece.
    func folder(of summary: PieceSummary) -> ImportFolder? {
        guard let project = summary.id, let original = summary.originals.first(where: \.isDocument),
              let link = OriginalLinks.load(project: project, original: original.id, in: links) else { return folders.count == 1 ? folders.first : nil }
        return folders.first { $0.id == link.folderId }
    }

    /// The import of the files the player left ticked starts in the background of the library.
    func add(_ job: ImportJob) {
        guard !job.items.isEmpty else { return }
        if var folder = ImportFolders.folder(job.folderId, in: root), folder.linked == nil {
            folder.linked = job.linked
            ImportFolders.keep(folder, in: root)
            load()
        }
        ImportRunner.shared.start(job)
    }

    /// «Держать на этом iPad» on or off for a playlist: on, a copy of each of its linked PDFs is read now from its folder
    /// and kept here, for when there is no connection; off, the copies go. `playlists` are the playlists each piece is on,
    /// by project id (the library's playlists file, v1.7 p-4).
    func keep(_ playlist: String, _ on: Bool, pieces: [URL: PieceSummary], playlists: [String: [String]]) async {
        var names = kept
        if on { names.insert(playlist) } else { names.remove(playlist) }
        KeptCopies.setPlaylists(names, in: root)
        kept = names
        let lists = { (summary: PieceSummary) in summary.id.flatMap { playlists[$0] } ?? [] }
        let linked = pieces.values.filter { lists($0).contains(playlist) && AwayPdf.isAway($0) }
        guard on else {
            let stillKept = Set(pieces.values.filter { lists($0).contains { names.contains($0) } }.compactMap(\.id))
            for summary in linked { if let id = summary.id, !stillKept.contains(id) { KeptCopies.remove(project: id) } }
            return
        }
        keeping = (playlist, 0, linked.count)
        for (index, summary) in linked.enumerated() {
            if let project = summary.id, let original = summary.originals.first(where: \.isDocument),
               let link = OriginalLinks.load(project: project, original: original.id, in: links), !KeptCopies.has(project: project),
               case .success(let data) = await AwayPdf.bytes(link, folders: root), CloudSync.hash(data) == (original.sha256 ?? link.sha256) {
                KeptCopies.keep(data, project: project)
            }
            keeping = (playlist, index + 1, linked.count)
        }
        keeping = nil
    }

    /// A playlist renamed (v1.7 p-4): «Держать на этом iPad», kept by name, goes with it.
    func renamed(_ old: String, to new: String) {
        guard kept.contains(old) else { return }
        kept = kept.subtracting([old]).union([new])
        KeptCopies.setPlaylists(kept, in: root)
    }

    /// A playlist deleted (v1.7 p-4, E-playlists-7): «Держать на этом iPad» goes with it, and the copies no other kept
    /// playlist needs. `playlists` are the playlists each piece is on, as they were before it went.
    func deleted(_ playlist: String, pieces: [URL: PieceSummary], playlists: [String: [String]]) async {
        guard kept.contains(playlist) else { return }
        await keep(playlist, false, pieces: pieces, playlists: playlists)
    }

    /// A folder kept here that is the one at `url`, by where its bookmark leads.
    private func same(as url: URL) -> ImportFolder? {
        let path = url.standardizedFileURL.resolvingSymlinksInPath().path
        return folders.first { folder in
            var stale = false
            guard let place = try? URL(resolvingBookmarkData: folder.bookmark, options: [], relativeTo: nil, bookmarkDataIsStale: &stale) else { return false }
            return place.standardizedFileURL.resolvingSymlinksInPath().path == path
        }
    }
}

/// What «Проверить папку» found: the folder's review, or the folder lost, to pick again in Files.
enum FolderRecheck {
    case review(FolderReview)
    case lost(ImportFolder)
}
