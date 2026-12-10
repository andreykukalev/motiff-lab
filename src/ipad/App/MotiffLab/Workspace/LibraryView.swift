import SwiftUI

/// The library (version 0.2, Andrei's approved screens ux-prototype/v2/screens/lib-1-list.png and lib-4-props.png; spec
/// library-on-call, Andrei 2026-12-01). The app opens on the piece left last (`LibraryLaunch.swift`); the library is
/// called over it as a panel (`LibraryPanel`), and this screen is «Вся библиотека», where the rarer work is done, with
/// «К нотам» back to that piece. The pieces are «Продолжить», the cards of the pieces opened last, and a list with Title,
/// Composer, Playlists and Opened columns and an index at the edge, searched, filtered by composer, tag and playlist, in two
/// tabs, «Пьесы» and «Плейлисты». With no piece yet, «Откройте первую пьесу» shows the ways in (`FirstPiecePage`). A
/// piece's properties (title, composer, tags, playlists) are edited from a long press or a swipe on its line, which also
/// deletes it (#479).
/// The pieces are project files in the app's Documents (0019 section 2.3), read by music-core (`project.summary`) without
/// opening them; the library's model (`LibraryModel`) holds them and opens, switches and deletes a piece. One Add piece
/// action holds the ways in; the overflow imports a project file. Everything here runs on the device and is free; signed
/// in, the pieces sync with the player's other devices by themselves (version 0.2, `CloudSync`), and a project saved
/// online that is still not here is listed at the end of the pieces, to download (0014, #335, #479; `LibraryOnline.swift`).
/// The search's keyboard goes away when the list scrolls or empty space is tapped. Here, in the folder that knows every
/// feature, because the screen composes the library with the account, the imports, the Reference and the piece's screen.
struct LibraryView: View {
    let text = UIText.current
    @EnvironmentObject var account: Account
    /// The device's settings.
    @EnvironmentObject private var deviceSettings: DeviceSettings
    @StateObject var library = LibraryModel(opened: { RecognitionQueue.shared.opened($0) }, pieceLeft: { PageViewModel.shared.pieceClosed() })
    @State private var settings = false
    /// The Reference's circle of fifths, open over the library.
    @State private var reference = false
    /// The way in chosen on «Добавить пьесу»'s menu, the panel's or a card of the first-launch page, which `addingPieces`
    /// presents (v1.12): one host, so the ways are never a sheet over the same cards.
    @State var way: AddPieceWay?
    /// The library's panel over the piece (spec library-on-call §2), and what it keeps from one opening to the next.
    @State var panelOpen = false
    @State var panelState = LibraryPanelState()
    /// The desk covers the screen while the app opens on the piece left last, and while the panel puts another piece in
    /// place of the one on screen (`LibraryLaunch.swift`).
    @State var covered = true
    @State private var choosing = false
    /// The projects saved online that are not on this iPad (#335); none while signed out or offline.
    @State var online: [OnlineProject] = []
    /// Saving online and sync, on until the player turns it off in Settings (version 0.2).
    @AppStorage(CloudSync.onKey) var syncOn = true
    @State var syncing = false
    /// How many pieces stay on this iPad because the free account's room online is full (0025 section 8).
    @State var overQuota = 0
    /// The pieces a pass resolved with a conflict (v1.6 c-17b), until the player hides them.
    @State var conflicts: [SyncConflict] = []
    @Environment(\.scenePhase) var phase
    @State private var editing: LibraryEntry?
    /// Whether the search is typed in: off when the list scrolls or empty space is tapped (#479).
    @FocusState private var searching: Bool
    /// «Импорт папки» (version 0.5): the folders imported, their review and «Держать на этом iPad».
    @StateObject private var folderImport = FolderImportModel()
    /// «Распознать ноты» for several pieces: those picked while choosing (nil when not), and the batch's consent.
    @State private var chosen: Set<URL>?
    @State private var consenting = false
    /// «Выбрать» → «В плейлист…» (v1.7 p-4): the pieces picked (nil when not picking), and a playlists' step asked.
    @State private var picking: Set<URL>?
    @State private var playlistAsk: PlaylistAsk?
    @ObservedObject private var recognitionQueue = RecognitionQueue.shared
    /// Concert mode, kept on this iPad across pieces (PageViewModel): the header says so while it is on.
    @ObservedObject private var pageViews = PageViewModel.shared

    var body: some View {
        living(presenting(
            NavigationStack {
                shelfScreen
                    .toolbar(.hidden, for: .navigationBar)
                    .navigationDestination(item: $library.piece) { piece in
                        PieceScreen(piece: piece, switchView: { landing in await library.switchView(from: piece, to: landing) }, openFile: { file, landing in await library.openFile(file, at: landing) })
                            .id(piece.id)
                            // «Библиотека» in the bar opens the panel over this piece (spec library-on-call §2).
                            .environment(\.openLibrary, { openPanel() })
                    }
            }
            .overlay { if covered { LaunchDesk() } }
            .overlay { panelLayer }
        ))
    }

    /// «Вся библиотека»: the header, the lines under it, then «Продолжить» and the shelf, or the first-launch page.
    private var shelfScreen: some View {
        let page = LibraryPage.of(library.entries, library.query, tab: library.tab, picked: library.picked, playlists: library.shelfPlaylists, locale: Locale(identifier: text.language))
        // The header keeps the kit's space below the status bar (v0.5 put it right under the clock): the scroll view
        // runs up under the bar, and its content starts the bar's height plus the page's padding down, so the space
        // never depends on whether a scroll view with a hidden navigation bar insets its content by itself.
        return GeometryReader { window in
        let bar = Self.statusBar(window.safeAreaInsets.top)
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: CGFloat.ds("s-6")) {
                    header
                    MainEnvironmentLine(account: account, text: text)
                    ImportBanner(runner: ImportRunner.shared, text: text)
                    RecognitionTop(queue: recognitionQueue, text: text, chosen: $chosen, entries: library.entries, shown: page.pieces) { consenting = true }
                    PlaylistPickingBar(picked: $picking, shown: page.pieces, playlists: library.shelfPlaylists, text: text) { playlist, pieces in
                        Task { if case .done = await library.addToPlaylist(playlist.id, pieces) { picking = nil } }
                    } create: { pieces in
                        playlistAsk = .create(pieces: pieces)
                    }
                    if let problem = library.problem {
                        Text(problem)
                            .dsType(.label)
                            .foregroundStyle(Color.ds("danger"))
                            .accessibilityAddTraits(.isStaticText)
                    }
                    if overQuota > 0 {
                        Text(text.format("online.overQuota", String(overQuota), String(CloudSync.freeProjectsOnline)))
                            .dsType(.label)
                            .foregroundStyle(Color.ds("ink-2"))
                    }
                    if !conflicts.isEmpty { conflictLines }
                    playlistsLine
                    if library.projects.isEmpty {
                        // No piece yet (spec library-on-call §4): the ways in, and the ones saved online as cards.
                        FirstPiecePage(text: text, online: online, demo: openDemo, starter: openStarter, choose: { way = $0 }, getHere: { project in Task { await getHere(project) } })
                    } else {
                        ContinueShelf(items: library.continuing, summaries: library.summaries, text: text, cardWidth: 168, edit: { entry in
                            searching = false
                            editing = entry
                        }, delete: { url in
                            deleteHereAndOnline(url)
                        }, open: { url in
                            searching = false
                            Task { await library.openProject(url) }
                        })
                        LibraryShelfView(page: page, composers: library.composers, tags: library.tags, playlists: library.playlists, hasGuitar: library.entries.contains { $0.sources.contains(.guitar) }, tab: $library.tab, query: $library.query, picked: $library.picked, text: text, playlistAccessory: playlistToggle, marks: marks, online: onlineTab, playlistControls: playlistControls) { url in
                            searching = false
                            Task { await library.openProject(url) }
                        } edit: { entry in
                            searching = false
                            editing = entry
                        } delete: { url in
                            deleteHereAndOnline(url)
                        }
                        // E-starter-2: «Начать с классики» under a small library; from five pieces on, in the menu only.
                        if library.entries.count < StarterShelf.quietFrom { starterShelf }
                    }
                }
                .padding(.horizontal, CGFloat.ds("s-12"))
                .padding(.top, bar + CGFloat.ds("s-10"))
                .padding(.bottom, CGFloat.ds("s-10"))
                // Empty space down to the screen's foot puts the search's keyboard away; a line's or a button's own
                // tap is drawn over it and keeps working.
                .frame(maxWidth: .infinity, minHeight: window.size.height + window.safeAreaInsets.top, alignment: .topLeading)
                .background {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { searching = false }
                        .accessibilityHidden(true)
                }
            }
            .scrollDismissesKeyboard(.immediately)
            .ignoresSafeArea(edges: .top)
            .overlay(alignment: .trailing) {
                if page.indexed && !page.isEmpty {
                    LibraryIndex(letters: LibraryShelf.indexLetters(page.initials), text: text) { letter in
                        guard let at = LibraryShelf.target(letter, in: page.initials, locale: Locale(identifier: text.language)) else { return }
                        // Just below the status bar, which the scroll view runs under.
                        let frame = window.size.height + window.safeAreaInsets.top
                        proxy.scrollTo(page.id(at: at), anchor: UnitPoint(x: 0, y: frame > 0 ? bar / frame : 0))
                    }
                    .padding(.trailing, CGFloat.ds("s-2"))
                }
            }
        }
        }
        .background(Color.ds("desk").ignoresSafeArea())
        .disabled(library.opening)
        .overlay { if library.opening { ProgressView() } }
    }

    /// Sheets, the file chooser and the dialogs over the library and the piece alike: presented from outside the stack, so
    /// they show over a piece too (Add piece from the panel, a piece whose PDF is away).
    private func presenting(_ content: some View) -> some View {
        content
            .sheet(isPresented: $settings) { SettingsSheet(settings: DeviceSettings.shared, account: account, text: text) }
            .sheet(isPresented: $reference) { ReferenceSheet(text: text, settings: deviceSettings) }
            .sheet(item: $editing) { entry in
                PiecePropertiesSheet(entry: entry, summary: library.summaries[entry.url], composers: library.composers, libraryTags: library.tags, libraryPlaylists: library.shelfPlaylists.map(\.name).sorted { $0.localizedStandardCompare($1) == .orderedAscending }, text: text) { names in
                    let kept = await library.keepPlaylists(of: entry.url, names)
                    await library.reload()
                    return kept
                }
            }
            .sheet(item: $library.away) { prompt in
                AwayPieceSheet(prompt: prompt, text: text, recheck: recheck(prompt)) { found in
                    await library.openFound(prompt.url, found, title: prompt.summary.playersTitle)
                }
            }
            .fileImporter(isPresented: $choosing, allowedContentTypes: OpenPiece.openable) { result in
                Task { await library.open(result) }
            }
            .folderImport(folderImport, text: text, summaries: library.summaries, account: account) { await library.reload() } open: { url in await library.openProject(url) }
            .recognition(chosen: $chosen, consenting: $consenting, account: account, entries: library.entries, text: text) { settings = true } reload: { await library.reload() }
            .playlistDialogs(library, ask: $playlistAsk, text: text) { old, new in
                folderImport.renamed(old, to: new)
            } deleting: { name in
                // Before it goes: the pieces it holds, for the copies «Держать на этом iPad» kept for it.
                let pieces = library.summaries, playlists = library.playlistNames
                Task { await folderImport.deleted(name, pieces: pieces, playlists: playlists) }
            } done: {
                picking = nil
            }
            // Last, so its file importers stand beside the library's own, never inside a view that holds one. From the panel,
            // the piece made or picked takes the place of the one on screen.
            .addingPieces($way, text: text) { result in
                replacingPiece { await library.open(result) }
            } folder: { result in
                // Once Files has gone, «Что нашлось» comes.
                folderImport.later { folderImport.picked(result, pieces: library.summaries) }
            }
            // One way of picking pieces at a time: to recognise, or for a playlist.
            .onChange(of: chosen != nil) { _, on in if on { picking = nil } }
            .onChange(of: picking != nil) { _, on in if on { chosen = nil } }
    }

    /// The library's life: the launch on the piece left last, the sync passes (at launch, back in the app, after the piece
    /// changes and on sign-in, spec library-on-call's lead decision 1), and what another environment or a cleared library
    /// resets.
    private func living(_ content: some View) -> some View {
        content
            .task {
                #if DEBUG
                let screensFile = ScreensHook.start()
                #endif
                await library.reload()
                // Built again in a new interface language: the piece that was open comes back where it was; else the app
                // opens on the piece left last (spec library-on-call §1), unless the screenshot test opens a file.
                if let again = InterfaceLanguage.shared.takeReopen() {
                    await library.openFile(again.file, at: again.landing)
                } else {
                    #if DEBUG
                    if screensFile == nil { _ = await library.reopenLast() }
                    #else
                    _ = await library.reopenLast()
                    #endif
                }
                await uncover()
                await refreshOnline()
                #if DEBUG
                if let screensFile {
                    let made = await ScreensHook.project(for: screensFile) { try? await RecordingPiece.make($0, text: text).get() }
                    if let made { await library.reload(); await library.openProject(made) } else { await library.open(.success(screensFile)) }
                }
                #endif
            }
            // Another piece, or back to «Вся библиотека»: the piece left was saved as its screen went; a pass syncs it.
            .onChange(of: library.piece?.file) { _, _ in
                Task { await library.reload(); await refreshOnline() }
            }
            // Signed in or out: the projects saved online come or go.
            .onChange(of: account.player) { _, _ in Task { await refreshOnline() } }
            // Back in the app: what changed on another device meanwhile comes here; going, the piece's picture is kept.
            .onChange(of: phase) { before, now in
                if now == .active { Task { await refreshOnline() } }
                if before == .active && now == .inactive && !panelOpen { keepPicture() }
            }
            .onChange(of: syncOn) { _, on in
                if on { Task { await refreshOnline() } }
            }
            // Another environment (Settings): its own library and its own pieces online, nothing carried over.
            .onChange(of: account.environment) { _, _ in
                online = []
                overQuota = 0
                conflicts = []
                picking = nil
                library.playlistsNewerOnline = false
                library.showProblem(nil)
                library.picked = nil
                panelState = LibraryPanelState()
                Task { await library.reload(); await refreshOnline() }
            }
            // The Test library cleared (Settings · About, `TestLibrary`): read again from what is left, nothing.
            .onChange(of: account.libraryCleared) { _, _ in online = []; overQuota = 0; conflicts = []; picking = nil; library.picked = nil; folderImport.load(); Task { await library.reload(); await refreshOnline() } }
            // Another tab (the model starts its order and forgets the group picked): the keyboard goes away.
            .onChange(of: library.tab) { _, _ in searching = false }
    }

    /// The space the status bar takes at the top: the window's top safe area, and never less than the bar's height on an
    /// iPad (s-6), for a window whose safe area does not include it.
    static func statusBar(_ safeTop: CGFloat) -> CGFloat {
        Swift.max(safeTop, CGFloat.ds("s-6"))
    }

    /// «К нотам» while there is a piece to go back to, the library's name, the search, Add piece, the overflow and the
    /// account (lib-1).
    private var header: some View {
        HStack(alignment: .center, spacing: CGFloat.ds("s-4")) {
            // Back to the piece left last, where it was (spec library-on-call §2).
            if library.lastPiece != nil {
                Button {
                    searching = false
                    Task { _ = await library.reopenLast() }
                } label: {
                    HStack(spacing: CGFloat.ds("s-1")) {
                        Icon(name: "back", size: CGFloat.ds("icon-l"))
                        Text(text["library.toNotes"])
                    }
                }
                .buttonStyle(DSButtonStyle(kind: .secondary))
            }
            Text(text["library.title"])
                .dsType(.display)
                .foregroundStyle(Color.ds("ink"))
                .fixedSize()
                .accessibilityAddTraits(.isHeader)
            EnvironmentMark(account: account, text: text)
            // Concert mode on (spec score-reading §5): a quiet label, which a touch turns off (the version plan's decision 5);
            // the next piece opened shows only its pages while it stays (E-concert-7).
            if pageViews.settings.concert {
                Button(text["pageView.concert"]) { pageViews.choose(concert: false) }
                    .buttonStyle(DSButtonStyle(kind: .quiet))
                    .accessibilityHint(text["pageView.concertOff"])
            }
            Spacer(minLength: CGFloat.ds("s-4"))
            if !library.projects.isEmpty {
                LibrarySearchField(search: $library.query.search, text: text, focus: $searching)
            }
            // The Reference: the circle of fifths in one tap.
            Button(text["reference.open"]) { reference = true }
                .buttonStyle(DSButtonStyle(kind: .quiet))
                .accessibilityHint(text["reference.openHint"])
            // The ways in at once, as a menu (v1.12, the lead's decision 1; E-first-1): no sheet of the cards the first page has.
            Menu {
                AddPieceMenu(text: text) { chosen in
                    searching = false
                    way = chosen
                } demo: {
                    searching = false
                    openDemo()
                } more: {
                    StarterMenu(text: text) { starter in
                        searching = false
                        openStarter(starter)
                    }
                }
            } label: {
                HStack(spacing: CGFloat.ds("s-2")) {
                    Icon(name: "plus")
                    Text(text["library.addPiece"])
                }
            }
            .menuStyle(.button)
            .buttonStyle(DSButtonStyle(kind: .primary))
            Menu {
                Button {
                    choosing = true
                } label: {
                    Text(text["home.importProject"])
                }
                Button(text["recognition.choose"]) { chosen = [] }
                FolderMenuItems(folders: folderImport.folders, text: text) { folder in folderImport.recheck(folder, pieces: library.summaries) }
            } label: {
                Icon(name: "more", size: CGFloat.ds("icon-l"))
                    .foregroundStyle(Color.ds("ink-2"))
                    .frame(width: CGFloat.ds("h-touch"), height: CGFloat.ds("h-touch"))
            }
            .accessibilityLabel(text["library.more"])
            if account.isAvailable {
                Button {
                    settings = true
                } label: {
                    // Signed in, the player's photo or initial (their profile's); signed out, the person.
                    if let name = account.shownName {
                        PlayerAvatar(name: name, image: account.profile?.image, size: CGFloat.ds("h-touch"))
                    } else {
                        Icon(name: "user", size: CGFloat.ds("icon-l"))
                            .foregroundStyle(Color.ds("accent"))
                            .frame(width: CGFloat.ds("h-touch"), height: CGFloat.ds("h-touch"))
                            .background(Color.ds("accent-tint"), in: Circle())
                    }
                }
                .accessibilityLabel(account.shownName.map { text.format("account.open", $0) } ?? text["account.title"])
            }
        }
    }

    /// «Держать на этом iPad» beside a playlist's name.
    private var playlistToggle: (String) -> AnyView {
        { name in AnyView(KeepPlaylistToggle(model: folderImport, playlist: name, summaries: library.summaries, playlists: library.playlistNames, text: text)) }
    }

    /// What the playlists offer (v1.7 p-4): nothing while their file is a later build's or damaged (E-playlists-6).
    private var playlistControls: PlaylistControls {
        var controls = PlaylistControls(editable: library.playlistsEditable) { ask in
            playlistAsk = ask
        } remove: { entry in
            guard let id = library.picked?.playlist else { return }
            Task { _ = await library.removeFromPlaylist(id, [entry.url]) }
        } move: { pieces, before in
            guard let id = library.picked?.playlist else { return }
            Task { _ = await library.movePieces(pieces, in: id, before: before) }
        }
        // «Выбрать» → «В плейлист…», as in Files: not while picking already.
        if picking == nil && library.playlistsEditable { controls.select = { picking = [] } }
        return controls
    }

    /// One quiet line when the playlists file here cannot be read or is a later build's, or the copy online is (v1.7 p-4,
    /// E-playlists-6), as a piece's read-only line.
    @ViewBuilder
    private var playlistsLine: some View {
        if let note = library.playlistsNote {
            Text(note)
                .dsType(.label)
                .foregroundStyle(Color.ds("ink-2"))
        }
    }

    /// The pieces picked to recognise, a tap on a PDF-only piece picking or unpicking it, and each piece's recognition.
    private var marks: LibraryMarks {
        if let picking {
            return LibraryMarks(chosen: picking, toggle: { entry in
                if self.picking?.contains(entry.url) == true { self.picking?.remove(entry.url) } else { self.picking?.insert(entry.url) }
            }, status: { url in recognitionQueue.status(of: url) }, anyPiece: true)
        }
        return LibraryMarks(chosen: chosen, toggle: { entry in
            guard entry.withoutNotes, chosen != nil else { return }
            if chosen?.contains(entry.url) == true { chosen?.remove(entry.url) } else { chosen?.insert(entry.url) }
        }, status: { url in recognitionQueue.status(of: url) }, rename: { entry, field, value in
            Task { await library.rename(entry, field, to: value) }
        })
    }

    /// «Проверить папку» for a piece whose PDF was not found, when it came from a folder imported here.
    private func recheck(_ prompt: AwayPrompt) -> (() -> Void)? {
        guard let folder = folderImport.folder(of: prompt.summary) else { return nil }
        return { folderImport.later { folderImport.recheck(folder, pieces: library.summaries, target: prompt.url) } }
    }
}

extension OpenPiece: Hashable {
    static func == (lhs: OpenPiece, rhs: OpenPiece) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
