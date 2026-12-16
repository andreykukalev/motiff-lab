import SwiftUI

/// The library of «Полка» and the piece screen it opens (version 2.0, stage 1; brief 4.1, 6.8.7): the one owner of the
/// library's state (`LibraryModel`, the sync with the pieces online, the files being added). The app opens on the piece
/// opened last when it opens on its notes, else on the library (the first-launch page while it is empty, B-99); a piece
/// opened shows its screen, and its «Библиотека» comes back here. A piece that is only a PDF or a recording has no screen
/// in stage 1 (the piece screen is the notes'), so it stays in the library. The library is read again and synced as a
/// piece is left, on sign-in, back in the app and when saving online is turned on, as the kept sync asks. «Сведения о
/// пьесе» of the piece on the screen (its «Ещё») is the library's dialog, shown here over the piece screen.
struct PolkaLibraryRoot: View {
    /// What the piece screen asks of the library over itself: its details (B-61), then the deleting they ask for.
    private enum PieceAsking {
        case details, delete
    }

    /// The sample panel over the piece screen for the pictures of its place (`-ml-polka-panel`, PolkaPieceUITests).
    private static var samplePanel: String? {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-ml-polka-panel") ? "Панель" : nil
        #else
        nil
        #endif
    }

    /// Whether the piece opens on the piece screen of stage 1: its notes, not a PDF alone or a recording.
    static func opensOnNotes(_ piece: OpenPiece) -> Bool {
        !piece.isDocument && piece.recording == nil
    }

    @EnvironmentObject private var account: Account
    @StateObject private var library: LibraryModel
    /// What the library shows (its section, its list, the groups folded), kept while a piece is open.
    @StateObject private var browser: PolkaLibraryBrowser
    @StateObject private var sync = LibrarySync(copyTitle: LibrarySync.copyTitle(.current))
    @StateObject private var adding = PolkaLibraryAdding()
    /// The pieces' key, meter, tempo and where they stopped, read as their lines show (kept while a piece is open).
    @StateObject private var facts = PolkaLibraryFacts(language: AppLanguage.current)
    @AppStorage(CloudSync.onKey) private var syncOn = true
    @Environment(\.scenePhase) private var phase
    @State private var launched = false
    @State private var pieceAsking: PieceAsking?
    /// What the library tells over the piece screen: its piece would not be deleted.
    @State private var pieceTold: PolkaPieceSession.Notice?

    init() {
        #if DEBUG
        // The walk's fresh library forgets, before the library reads them, what an earlier walk left on the iPad: the
        // pieces opened last, the selections saved and sight-reading left on (ScreensHook.resets).
        if ScreensHook.resets {
            RecentPieces.save([], ProjectFiles.folder, to: .standard)
            PolkaLibrarySelections.write([])
            PageViewModel.shared.choose(concert: false)
        }
        #endif
        let library = LibraryModel(language: AppLanguage.current, opened: { RecognitionQueue.shared.opened($0) },
                                   pieceLeft: { PageViewModel.shared.pieceClosed() })
        _library = StateObject(wrappedValue: library)
        _browser = StateObject(wrappedValue: PolkaLibraryBrowser(library: library))
    }

    var body: some View {
        Group {
            if !launched {
                PolkaColor.paper.ignoresSafeArea()
            } else if let piece = library.piece, Self.opensOnNotes(piece), !adding.several {
                // The dialog's keyboard is not the screen's: the screen keeps its shape under it, and so its orientation.
                ZStack {
                    PolkaPieceScreen(piece: piece, panel: Self.samplePanel, details: details(of: piece)) { library.piece = nil }
                        .id(piece.id)
                        .ignoresSafeArea(.keyboard)
                    pieceDialogs(piece)
                }
            } else {
                PolkaLibraryScreen(library: library, adding: adding, browser: browser, signedIn: account.player != nil,
                                   online: sync.online.count, getOnline: getOnline,
                                   delete: { sync.deleteHereAndOnline($0, account, library, syncOn: syncOn) })
                    .environmentObject(facts)
            }
        }
        .task { await launch() }
        // Another piece, or back to the library: the piece left was saved as its screen went; a pass syncs it. A piece opened
        // from the library leaves none, and its opening is not slowed by reading every project (LibraryModel.show).
        .onChange(of: library.piece?.file) { left, _ in
            pieceAsking = nil
            pieceTold = nil
            guard left != nil else { return }
            Task { await library.reload(); await refreshOnline() }
        }
        .onChange(of: account.player) { _, _ in Task { await refreshOnline() } }
        .onChange(of: phase) { _, now in if now == .active { Task { await refreshOnline() } } }
        .onChange(of: syncOn) { _, on in if on { Task { await refreshOnline() } } }
    }

    /// The launch: the library read (after the walk's `-ml-screens-reset` has cleared it and `-ml-screens-copies` filled
    /// it), then the piece opened last when it opens on its notes.
    private func launch() async {
        #if DEBUG
        if ScreensHook.active { await ScreensHook.start() }
        #endif
        await library.reload()
        if await library.reopenLast(), let piece = library.piece, !Self.opensOnNotes(piece) { library.piece = nil }
        launched = true
        await refreshOnline()
    }

    // MARK: - The details of the piece on the screen

    /// The library's line of the piece on the screen; nil for one it has none for (not saved to a file).
    private func entry(of piece: OpenPiece) -> LibraryEntry? {
        piece.file.flatMap { file in library.entries.first { $0.url == file } }
    }

    private func details(of piece: OpenPiece) -> PolkaPieceDetails? {
        entry(of: piece).map {
            PolkaPieceDetails(title: $0.title, composer: $0.composer, told: pieceTold) { pieceAsking = .details }
        }
    }

    @ViewBuilder private func pieceDialogs(_ piece: OpenPiece) -> some View {
        if let asking = pieceAsking, let entry = entry(of: piece) {
            let text = UIText.of(library.language)
            switch asking {
            case .details:
                PolkaLibraryDetails(entry: entry, library: library, text: text, open: piece.id,
                                    close: { pieceAsking = nil }, delete: { pieceAsking = .delete })
            case .delete:
                PolkaLibraryAskingDialog(asking: .delete([entry.url]), library: library, browser: browser, text: text,
                                         delete: { deleteOpen(piece, $0) }, ask: { _ in pieceAsking = nil }, tell: { _ in })
            }
        }
    }

    /// The piece on the screen deleted from its details. It is discarded first, so nothing writes its file back once
    /// it has gone (`ProjectFiles.discard`); then it goes here and online as from the library, and its screen leaves.
    /// A file that would not go (still on the disk, where nothing writes it meanwhile) keeps the piece on the screen
    /// and the screen says so; the piece is saved again as before, and once now, for what the wait did not write.
    private func deleteOpen(_ piece: OpenPiece, _ files: [URL]) {
        ProjectFiles.discard(piece: piece.id)
        sync.deleteHereAndOnline(files, account, library, syncOn: syncOn) {
            let kept = files.first { FileManager.default.fileExists(atPath: $0.path) }
            if let kept {
                ProjectFiles.keep(piece: piece.id)
                Task { try? await ProjectFiles.save(piece: piece.id, to: kept) }
            }
            guard library.piece?.id == piece.id else { return }
            if let kept {
                library.showProblem(nil)
                let title = library.entries.first { $0.url == kept }?.title ?? piece.title
                pieceTold = PolkaPieceSession.Notice(text: UIText.of(library.language).format("polkaLibrary.delete.failed", title))
            } else {
                library.piece = nil
            }
        }
    }

    private func refreshOnline() async {
        await sync.refresh(account, library, syncOn: syncOn)
    }

    /// «Загрузить сохранённые онлайн» (B-99): every piece saved online that is not here is kept here, then the library
    /// is read again.
    private func getOnline() {
        Task {
            for project in sync.online { _ = await account.online.keep(project) }
            await library.reload()
            await refreshOnline()
        }
    }
}

extension LibrarySync {
    /// A previous copy's title in `text`'s words, «{0} (прежняя копия, 11.11.2026, 20:40)», "{0}" standing for the
    /// piece's title.
    static func copyTitle(_ text: UIText) -> @Sendable (Date) -> String {
        let previous = text.format("sync.previousCopy", "{0}", "%@")
        let language = text.language
        return { made in previous.replacingOccurrences(of: "%@", with: when(made, language: language)) }
    }

    /// "11.11.2026, 20:40" in the interface's language, for a previous copy's title.
    nonisolated private static func when(_ date: Date, language: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: language)
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}
