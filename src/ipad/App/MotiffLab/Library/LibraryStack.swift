import Combine
import Foundation

/// A change of the stack as it was made, for its «Отменить» or «Вернуть» (`LibraryStack.undo`).
struct StackStep: Equatable, Sendable {
    /// What the change did to a playlist.
    enum OfPlaylist: Equatable, Sendable {
        /// The stack was saved as this new one: «Сохранить плейлистом», or by itself before another took its place.
        case made(ShelfPlaylist)
        /// «Обновить плейлист»: the playlist as it was, and its pieces since.
        case updated(ShelfPlaylist, to: [String])
    }

    let before: PieceStack
    let after: PieceStack
    var playlist: OfPlaylist?

    /// It took off every piece of this iPad.
    var cleared: Bool { !after.items.contains { $0.file != nil } }
}

/// What a change of the stack came to: made, with the step that takes it back; nothing to change; or not made, because
/// the stack or the playlists could not be written: then everything is as it was.
enum StackEdit: Equatable, Sendable {
    case done(StackStep)
    case unchanged
    case failed
}

/// What «Сделать стопкой» does at a playlist, known before the touch (SP-04).
enum StackOffer: Equatable, Sendable {
    /// None of its pieces is on this iPad, or the library has not been read yet.
    case nothing
    /// The stack is this playlist already.
    case same
    /// The stack is empty: its pieces lie on it at once.
    case atOnce
    /// The musician chooses between «Заменить стопку» and «Объединить».
    case choice(StackChoice)
}

struct StackChoice: Equatable, Sendable {
    /// The stack's pieces now.
    let count: Int
    /// The playlist that already is this stack; nil when it is saved nowhere, and is saved as `name` before it is replaced.
    let kept: String?
    let name: String
    /// «Объединить»: how many pieces it adds, and how many of the playlist are on the stack already.
    let adds: Int
    let already: Int
}

/// Whether the stack is saved, for its «•••» (SP-02): nowhere, as a playlist, or it differs from the one it was.
enum StackKeeping: Equatable, Sendable {
    case nowhere
    case saved(ShelfPlaylist)
    case differs(from: ShelfPlaylist)
}

/// The stack of the pieces worked on now (brief 4.1.22; behavior.md, part 11), one for the app, owned by the library's
/// root: the one place it is changed. The rules are `PieceStack`'s; here each change is written to this iPad
/// (`PieceStackFile`) before it is shown, so what is on the screen is what is kept. The stack never changes by itself but
/// for a piece the library no longer has and what the musician changed on another iPad (0054: `StackSharing`, `StackSync`).
/// A playlist changes only as the musician asks («Сохранить плейлистом», «Обновить плейлист»), or is made of a stack kept
/// nowhere before another takes its place: first the playlist, then the stack, so an app ended between the two loses
/// neither. It asks and tells nothing: the screens do.
@MainActor
final class LibraryStack: ObservableObject {
    /// The stack, with the pieces that are not on this iPad.
    @Published private(set) var stack = PieceStack()
    /// Its pieces that are here, as the library's lines, in the musician's order.
    @Published private(set) var rows: [LibraryEntry] = []
    @Published private(set) var keeping = StackKeeping.nowhere
    /// The last change of the whole stack (cleared, replaced, joined), to be taken back until the musician changes it again.
    @Published private(set) var back: StackStep?

    private let library: LibraryModel
    /// The environment's folder now (Main's or Test's): each has a stack of its own.
    private let folder: () -> URL
    private var file: PieceStackFile
    /// What it carries for the musician's other iPads.
    private var sharing = StackSharing()
    /// This iPad's clock, in milliseconds since 1970.
    private let clock: () -> Int64
    /// The file was read; until then nothing is written over it.
    private var isRead = false
    /// A change that waits for the playlists runs; another is not begun.
    private var isWaiting = false
    private var watching: AnyCancellable?

    init(library: LibraryModel, folder: @escaping () -> URL = { ProjectFiles.folder }, clock: @escaping () -> Int64 = { Int64(Date().timeIntervalSince1970 * 1000) }) {
        self.library = library
        self.folder = folder
        self.clock = clock
        file = PieceStackFile(folder: folder())
        read()
        // The library sets its files, their summaries and the playlists before the pieces made of them.
        watching = library.$entries.dropFirst().sink { [weak self] in self?.follow($0) }
    }

    /// The project files of its pieces on this iPad, in order; known from the launch, before the library is read.
    var files: [URL] {
        let folder = file.url.deletingLastPathComponent()
        return stack.items.compactMap { item in item.file.map { folder.appendingPathComponent($0) } }
    }

    func holds(_ entry: LibraryEntry) -> Bool {
        id(of: entry).map(stack.holds) ?? false
    }

    /// Whether the piece of a project file is on the stack; known from the launch.
    func holds(_ file: URL) -> Bool {
        stack.items.contains { $0.file == file.lastPathComponent } || (library.summaries[file]?.id.map(stack.holds) ?? false)
    }

    // MARK: - The pieces

    /// The pieces put on the stack, at the end, in the order given.
    @discardableResult
    func put(_ pieces: [LibraryEntry]) -> StackEdit {
        let items = pieces.compactMap { piece in piece.project.map { PieceStack.Item(id: $0, file: piece.url.lastPathComponent) } }
        guard !items.isEmpty else { return pieces.contains(where: holds) ? .unchanged : .failed }
        return change(to: items.reduce(stack) { $0.putting($1) })
    }

    @discardableResult
    func remove(_ pieces: [LibraryEntry]) -> StackEdit {
        change(to: stack.removing(Set(pieces.compactMap(id))))
    }

    /// «Очистить»: all that is seen here. What another iPad put and this one does not have stays.
    @discardableResult
    func clear() -> StackEdit {
        change(to: PieceStack().joining(unseen), isWhole: true)
    }

    /// The stack comes into view or leaves it: of the changes made before only a clearing is still taken back, for what it took may be kept nowhere else.
    func settle() {
        if back?.cleared == false { back = nil }
    }

    /// The piece moved before another of the stack, or to the end.
    @discardableResult
    func move(_ piece: LibraryEntry, before: LibraryEntry?) -> StackEdit {
        let next = before.flatMap(id)
        guard let id = id(of: piece), before == nil || next != nil else { return .unchanged }
        return change(to: stack.moving(id, before: next))
    }

    // MARK: - Beside the playlists

    /// What «Сделать стопкой» does at a playlist now.
    func offer(_ playlist: ShelfPlaylist) -> StackOffer {
        // Without the library's lines a full stack would look empty, and be replaced unsaved.
        guard !library.entries.isEmpty, isLibraryOfThisFolder else { return .nothing }
        let theirs = playlist.pieces.filter(here().contains)
        guard !theirs.isEmpty else { return .nothing }
        guard !rows.isEmpty else { return .atOnce }
        if stack.isSame(as: playlist.pieces, here: here()) { return .same }
        let already = theirs.filter(stack.holds).count
        return .choice(StackChoice(count: rows.count, kept: keptAs?.name, name: nextName(), adds: theirs.count - already, already: already))
    }

    /// «Сделать стопкой» and «Заменить стопку»: the stack is the playlist now. One kept nowhere becomes a playlist first,
    /// under `name` (the offer's), and stays as it is when that cannot be done. What was put on it meanwhile stays.
    func replace(with playlist: ShelfPlaylist, keepingAs name: String? = nil) async -> StackEdit {
        await waiting {
            guard offer(playlist) != .nothing else { return .unchanged }
            let before = stack
            var made: ShelfPlaylist?
            if !rows.isEmpty, keptAs == nil {
                made = await makePlaylist(before, name ?? nextName())
                guard made != nil else { return .failed }
            }
            let late = stack.items.filter { !before.holds($0.id) }
            let now = library.shelfPlaylists.first { $0.id == playlist.id } ?? playlist
            let next = (late + unseen).reduce(PieceStack.of(now.id, items(of: now))) { $0.putting($1) }
            let edit = change(to: next, playlist: made.map(StackStep.OfPlaylist.made), isWhole: true)
            if edit == .failed, let made { await takeBack(.made(made)) }
            return edit
        }
    }

    /// «Объединить»: the playlist's pieces that are not on the stack go at its end.
    func join(with playlist: ShelfPlaylist) -> StackEdit {
        guard playlist.pieces.contains(where: { here().contains($0) && !stack.holds($0) }) else { return .unchanged }
        return change(to: stack.joining(items(of: playlist)), isWhole: true)
    }

    /// «Сохранить плейлистом» and «Сохранить новым»: a new playlist of the stack, named by the day; its name is changed as
    /// any playlist's (`LibraryModel.renamePlaylist`).
    func save() async -> StackEdit {
        await waiting {
            guard !rows.isEmpty else { return .unchanged }
            guard let made = await makePlaylist(stack, nextName()) else { return .failed }
            let edit = change(to: stack.saved(as: made.id), playlist: .made(made))
            if edit == .failed { await takeBack(.made(made)) }
            return edit
        }
    }

    /// «Обновить плейлист»: the playlist the stack differs from holds what the stack does. Its pieces that are not on this
    /// iPad stay on it.
    func update() async -> StackEdit {
        await waiting {
            // As another iPad's sync may have left it a moment ago.
            await library.reloadPlaylists()
            guard case .differs(let playlist) = keeping else { return .unchanged }
            let pieces = stack.updating(playlist.pieces, here: here())
            guard case .done = await library.edit(.playlistsSet, ["id": playlist.id, "pieces": pieces]) else { return .failed }
            return .done(StackStep(before: stack, after: stack, playlist: .updated(playlist, to: pieces)))
        }
    }

    /// «Отменить», «Вернуть»: the step taken back, the stack first, so nothing is lost between the two. What was put on the
    /// stack since stays; a playlist changed since stays as it is. False when it could not be written.
    @discardableResult
    func undo(_ step: StackStep) async -> Bool {
        let last = back
        guard change(to: followed(stack.undoing(from: step.before, to: step.after), library.entries)) != .failed else { return false }
        // An older step taken back leaves the way back of the last one.
        back = step == last ? nil : last
        guard let playlist = step.playlist else { return true }
        return await takeBack(playlist)
    }

    // MARK: - Kept and shown

    /// Written, then shown; answers the step from the stack as it is now, with what was put on it while a playlist was made.
    private func change(to next: PieceStack, playlist: StackStep.OfPlaylist? = nil, isWhole: Bool = false) -> StackEdit {
        let before = stack
        guard next != stack || playlist != nil else { return .unchanged }
        let noted = sharing.noting(from: stack, to: next, at: clock())
        guard isRead, next == stack || write(next, noted) else { return .failed }
        show(library.entries)
        let step = StackStep(before: before, after: next, playlist: playlist)
        back = isWhole ? step : nil
        return .done(step)
    }

    /// Written together, then held.
    private func write(_ next: PieceStack, _ shared: StackSharing) -> Bool {
        guard file.write(.init(stack: next, sharing: shared)) else { return false }
        sharing = shared
        if next != stack { stack = next }
        return true
    }

    /// The pieces of a stack shared with other iPads that are not on this one: no step here takes off what the musician
    /// does not see.
    private var unseen: [PieceStack.Item] { sharing.online == nil ? [] : stack.away }

    /// One change with the playlists at a time: a second touch while it runs changes nothing.
    private func waiting(_ step: () async -> StackEdit) async -> StackEdit {
        guard !isWaiting else { return .unchanged }
        isWaiting = true
        defer { isWaiting = false }
        return await step()
    }

    private func read() {
        guard let kept = file.read() else {
            isRead = false
            return
        }
        isRead = true
        (stack, sharing) = (kept.stack, kept.sharing)
    }

    /// The library read its folder or its playlists: the stack of that folder, with the pieces as they are there now. Read
    /// again when the folder is another, when it could not be read before and when its file was cleared (`TestLibrary`).
    private func follow(_ entries: [LibraryEntry]) {
        let place = PieceStackFile(folder: folder())
        if place.url != file.url || !isRead || ((stack != PieceStack() || sharing != StackSharing()) && !file.exists) {
            file = place
            (stack, sharing, back) = (PieceStack(), StackSharing(), nil)
            read()
        }
        let next = followed(stack, entries)
        if isRead, next != stack { _ = write(next, sharing) }
        show(entries)
    }

    /// Whether the library's pieces are of the stack's folder: after the environment changed they are the other's until it
    /// reads its folder, and say nothing of this stack.
    private var isLibraryOfThisFolder: Bool {
        library.projects.first.map { ProjectFiles.isInFolder($0.url, folder: file.url.deletingLastPathComponent()) } ?? true
    }

    private func followed(_ stack: PieceStack, _ entries: [LibraryEntry]) -> PieceStack {
        guard isLibraryOfThisFolder else { return stack }
        // The library's order first, so of two files of one project the stack has the one the library lists.
        let pieces = (entries.map(\.url) + library.projects.map(\.url)).compactMap { url -> PieceStack.Shelf.Piece? in
            library.summaries[url].flatMap { summary in summary.id.map { .init(file: url.lastPathComponent, id: $0, formerIds: summary.formerIds) } }
        }
        let onPlaylists = library.playlistsFile == .damaged ? nil : Set(library.shelfPlaylists.flatMap(\.pieces))
        return stack.following(PieceStack.Shelf(files: Set(library.projects.map(\.url.lastPathComponent)), pieces: pieces, onPlaylists: onPlaylists, isShared: sharing.online != nil))
    }

    private func show(_ entries: [LibraryEntry]) {
        let byFile = Dictionary(entries.map { ($0.url.lastPathComponent, $0) }, uniquingKeysWith: { first, _ in first })
        let shown = isLibraryOfThisFolder ? stack.items.compactMap { $0.file.flatMap { byFile[$0] } } : []
        if shown != rows { rows = shown }
        let playlist = rows.isEmpty ? nil : library.shelfPlaylists.first { $0.id == stack.playlist }
        let now = playlist.map { stack.isSame(as: $0.pieces, here: here(entries)) ? StackKeeping.saved($0) : .differs(from: $0) } ?? .nowhere
        if now != keeping { keeping = now }
    }

    /// The ids of the pieces on this iPad, those of the stack whose files cannot be read now too.
    private func here(_ entries: [LibraryEntry]? = nil) -> Set<String> {
        Set((entries ?? library.entries).compactMap(\.project) + stack.items.filter { $0.file != nil }.map(\.id))
    }

    /// The piece's id; of one on the stack whose file cannot be read now, the stack's.
    private func id(of piece: LibraryEntry) -> String? {
        piece.project ?? stack.items.first { $0.file == piece.url.lastPathComponent }?.id
    }

    private func items(of playlist: ShelfPlaylist) -> [PieceStack.Item] {
        let files = Dictionary(library.entries.compactMap { entry in entry.project.map { ($0, entry.url.lastPathComponent) } }, uniquingKeysWith: { first, _ in first })
        return playlist.pieces.map { PieceStack.Item(id: $0, file: files[$0]) }
    }

    // MARK: - A playlist of the stack

    /// The playlist that is this stack: the one it was saved as, else any.
    private var keptAs: ShelfPlaylist? {
        if case .saved(let playlist) = keeping { return playlist }
        return library.shelfPlaylists.first { stack.isSame(as: $0.pieces, here: here()) }
    }

    /// «Стопка 30 декабря», or with the first number no playlist has: «Стопка 30 декабря (2)».
    private func nextName(_ base: String? = nil) -> String {
        let day = base ?? Self.name(Date(), language: library.language)
        let taken = Set(library.shelfPlaylists.map { $0.name.lowercased() })
        return taken.contains(day.lowercased()) ? (2...).lazy.map { "\(day) (\($0))" }.first { !taken.contains($0.lowercased()) } ?? day : day
    }

    static func name(_ day: Date, language: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: language)
        formatter.setLocalizedDateFormatFromTemplate("dMMMM")
        return UIText.of(language).format("library.stack.name", formatter.string(from: day))
    }

    /// A playlist of the stack's pieces, those not on this iPad too; nil when it could not be made, or the library is
    /// another environment's since: that one's stack is not to be changed.
    private func makePlaylist(_ stack: PieceStack, _ name: String) async -> ShelfPlaylist? {
        let place = file.url
        guard case .done(let playlists, let id?) = await library.edit(.playlistsCreate, ["name": nextName(name), "pieces": stack.ids]) else { return nil }
        return place == file.url ? playlists.first { $0.id == id } : nil
    }

    /// What a step did to a playlist taken back, while that playlist is still as the step left it.
    @discardableResult
    private func takeBack(_ change: StackStep.OfPlaylist) async -> Bool {
        switch change {
        case .made(let made):
            // It goes only while the stack holds all it kept, in its order: else it is the one copy.
            guard library.shelfPlaylists.contains(made), stack.ids.filter(Set(made.pieces).contains) == made.pieces else { return true }
            if case .failed = await library.edit(.playlistsDelete, ["id": made.id]) { return false }
        case .updated(let playlist, let pieces):
            guard library.shelfPlaylists.first(where: { $0.id == playlist.id })?.pieces == pieces else { return true }
            if case .failed = await library.edit(.playlistsSet, ["id": playlist.id, "pieces": playlist.pieces]) { return false }
        }
        return true
    }
}

/// The stack on all the musician's iPads (0054): what the sync reads, and what it keeps here. The piece open and the steps of
/// «Отменить» are not touched.
extension LibraryStack: SharedStackStore {
    func current(in folder: URL) -> StackCopy? {
        guard isRead, PieceStackFile(folder: folder).url == file.url else { return nil }
        let formerIds = library.summaries.values.compactMap { summary in summary.id.map { ($0, summary.formerIds) } }.filter { !$0.1.isEmpty }
        return StackCopy(stack: sharing.shared(stack), online: sharing.online, formerIds: Dictionary(formerIds, uniquingKeysWith: +))
    }

    func keep(_ shared: SharedStack, _ online: StackOnline, over copy: StackCopy, in folder: URL) -> Bool {
        // Not while a step waits for the playlists: it began from the stack as it is.
        guard !isWaiting, let now = current(in: folder), now.stack == copy.stack, now.online == copy.online else { return false }
        let known = StackSharing(shared, online), files = Dictionary(stack.items.map { ($0.id, $0.file) }, uniquingKeysWith: { first, _ in first })
        let items = shared.pieces.map { PieceStack.Item(id: $0.id, file: files[$0.id] ?? nil) }
        guard known != sharing || items != stack.items || shared.playlist != stack.playlist else { return true }
        guard write(PieceStack.of(shared.playlist, items), known) else { return false }
        follow(library.entries)
        return true
    }

    func saved(_ shared: SharedStack, as account: String?, in folder: URL) {
        guard current(in: folder) != nil, let online = sharing.online, online.account == account else { return }
        _ = write(stack, sharing.knowing(saved: shared))
    }

    /// The musician changed the stack and the copy online does not say so yet.
    var isUnsent: Bool {
        sharing.shared(stack).latest > sharing.online?.agreed ?? 0
    }
}
