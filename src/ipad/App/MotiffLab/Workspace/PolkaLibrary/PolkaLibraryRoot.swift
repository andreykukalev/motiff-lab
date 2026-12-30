import SwiftUI

/// The library of «Полка» and the piece screen it opens (version 2.0, stages 1 and 2; brief 4.1, 6.8.7): the one owner of
/// the library's state (`LibraryModel`, the sync with the pieces online, the files being added). The app opens on the
/// piece opened last, else on the library (the first-launch page while it is empty, B-99); a piece opened shows its
/// screen, the notes' (PolkaPieceScreen) or, for a piece that is only its recording or only a PDF, the recording's
/// (PolkaRecordingScreen) or the PDF's (PolkaPdfScreen), and its «Библиотека» comes back here. The library is read again
/// and synced as a piece is left, on sign-in, back in the app and when saving online is turned on, as the kept sync asks. «Сведения о
/// пьесе» of the piece on the screen (its «Ещё») is the library's dialog, shown here over the piece screen.
struct PolkaLibraryRoot: View {
    /// What the piece screen asks of the library over itself: its details (B-61), then the deleting they ask for.
    private enum PieceAsking { case details, delete }

    /// The sample panel over the piece screen for the pictures of its place (`-ml-polka-panel`, PolkaPieceUITests).
    private static var samplePanel: String? {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-ml-polka-panel") ? "Панель" : nil
        #else
        nil
        #endif
    }

    @EnvironmentObject private var account: Account
    @StateObject private var library: LibraryModel
    /// What the library shows (its section, its list, the piece opened last), kept while a piece is open.
    @StateObject private var browser: PolkaLibraryBrowser
    @StateObject private var sync = LibrarySync(copyTitle: LibrarySync.copyTitle(.current))
    @StateObject private var adding = PolkaLibraryAdding()
    /// The account's window and «Настройки», over whichever screen is on.
    @StateObject private var windows = PolkaAccountWindows()
    /// The assistant's one consent, for «Настройки» and every piece's assistant: withdrawn in one, it is withdrawn in all.
    @StateObject private var consent = AssistantConsent()
    /// The pieces' key, meter, tempo and where they stopped, read as their lines show (kept while a piece is open).
    @StateObject private var facts: PolkaLibraryFacts
    /// Another piece opened from a piece's screen, and the list under its title, which opens it.
    @StateObject private var another: PolkaAnotherPiece
    @State private var pieceList: PolkaPieceList
    /// «Сделать основными» of other notes of the piece on the screen, which opens it again.
    @StateObject private var mainNotes: PolkaMainNotes
    /// What changes the materials of the piece on the screen, and asks about them over it.
    @StateObject private var materials: PolkaMaterialsKeeper
    /// The open piece under the library, its sound and what of a take shows there.
    @StateObject private var sound: PolkaLibrarySound
    /// The labels of приёмы across the library, for the library's «Метки приёмов» and every piece's screen.
    @StateObject private var labels: LabelCatalogue
    /// The pieces worked on now, for the library and every piece's screen.
    @StateObject private var stack: LibraryStack
    /// The pieces open besides the one on the screen, and those made ready.
    @StateObject private var open: PolkaOpenPieces
    /// What comes from outside (a recording's file shared or opened with the app, a video's sound): its dialogs
    /// stand over whichever screen is on, and the piece it was added to opens on the recording.
    @ObservedObject private var intake = PolkaIntake.shared
    @AppStorage(CloudSync.onKey) private var syncOn = true
    @Environment(\.scenePhase) private var phase
    @State private var launched = false
    @State private var pieceAsking: PieceAsking?
    /// What the library tells over the piece screen: its piece would not be deleted.
    @State private var pieceTold: (what: PolkaSessionNotice, on: Int32?)?
    /// The piece being opened from a label and how (at a place walked along, or two places side by side), handed to
    /// its screen as it is made; nil once the piece is left, and for a piece opened any other way.
    @State private var arriving: PolkaLabelArriving?

    init() {
        #if DEBUG
        PolkaWalkForgets.once
        #endif
        let library = LibraryModel(language: AppLanguage.current, opened: { RecognitionQueue.shared.opened($0) },
                                   pieceLeft: {
                                       PageViewModel.shared.pieceClosed()
                                       InkJournal.forget()
                                   })
        _library = StateObject(wrappedValue: library)
        _browser = StateObject(wrappedValue: PolkaLibraryBrowser(library: library))
        let mainNotes = PolkaMainNotes(reopening: PolkaPieceReopening(library: library))
        _mainNotes = StateObject(wrappedValue: mainNotes)
        _materials = StateObject(wrappedValue: PolkaMaterialsKeeper(library: library, mainNotes: mainNotes))
        _labels = StateObject(wrappedValue: LabelCatalogue(library: library))
        let stack = LibraryStack(library: library), facts = PolkaLibraryFacts(language: AppLanguage.current), another = PolkaAnotherPiece(library: library)
        let sound = PolkaLibrarySound()
        _stack = StateObject(wrappedValue: stack)
        _facts = StateObject(wrappedValue: facts)
        _another = StateObject(wrappedValue: another)
        _pieceList = State(initialValue: PolkaPieceList(text: another.text) { AnyView(PolkaStackList(stack: stack, facts: facts, another: another, close: $0)) })
        _sound = StateObject(wrappedValue: sound)
        _open = StateObject(wrappedValue: PolkaOpenPieces(library: library, stack: stack, sound: sound))
    }

    var body: some View {
        ZStack {
            if !launched {
                PolkaColor.paper.ignoresSafeArea()
            } else {
                PolkaOpenScreens(held: library.held, shown: shownPiece) { screen(of: $0, aside: $1) }
                if let away = awayShown {
                    awayScreen(away)
                } else if shownPiece == nil || sound.holds(shownPiece) {
                    libraryScreen
                }
            }
        }
        .environment(\.librarySound, sound)
        .environment(\.polkaMainNotes, mainNotes)
        .environment(\.polkaPieceList, pieceList)
        .onChange(of: shownPiece?.id) { _, _ in sound.opened(shownPiece) }
        // Another piece asked for, its PDF away: what sounds or is recorded under the library stops, as before any other piece (E-takes-19).
        .onChange(of: awayShown?.id) { _, away in if away != nil { open.givesWay() } }
        .modifier(PolkaAccountWindowsHost(windows: windows, library: library))
        .environmentObject(windows)
        // The account's window and «Настройки» say what is saved online, and these save it now (PolkaAccountPage).
        .environmentObject(sync)
        .environmentObject(consent)
        .environmentObject(stack)
        .environmentObject(open.ahead)
        .modifier(PolkaMaterialsHost(keeper: materials, library: library))
        .modifier(PolkaIntakeHost(intake: intake, library: library))
        .modifier(PolkaPdfChecksHost(checks: browser.checks, readings: browser.readings, away: library.away, isResting: !launched || library.opening || (shownPiece != nil && !sound.holds(shownPiece))))
        .task { await launch() }
        // Another piece, or back to the library: the piece left was saved as its screen went; a pass syncs it. A piece opened
        // from the library leaves none, and its opening is not slowed by reading every project (LibraryModel.show).
        .onChange(of: library.piece?.file) { left, _ in
            pieceAsking = nil
            pieceTold = nil
            // A piece opened from a label is that piece alone: left, or another opened in its place, it is no longer.
            if arriving?.file != library.piece?.file { arriving = nil }
            // A recording that was to be shown on a piece no longer on the screen is not shown on the next.
            if let landing = intake.landing, landing.file != library.piece?.file { intake.landed() }
            guard left != nil else { return }
            Task { await library.reload(); await refreshOnline() }
        }
        // An opening from a label that did not bring its piece to the screen is over: the piece opens as any other next time.
        .onChange(of: library.opening) { _, opening in
            if !opening, arriving?.file != library.piece?.file { arriving = nil }
        }
        // A recording added from another app to the piece that sounds under the library is shown on its screen.
        .onChange(of: intake.landing?.file) { _, file in if let file, file == library.piece?.file { sound.comeBack() } }
        .onChange(of: materials.told) { _, told in if let told { pieceTold = (told, sound.seen) } }
        .onChange(of: another.told) { _, told in pieceTold = told.map { ($0, sound.seen) } }
        .onChange(of: windows.welcome) { _, welcome in
            if let welcome { pieceTold = (PolkaSessionNotice(text: welcome.words(UIText.of(library.language))), sound.seen) }
        }
        .onChange(of: [account.player, account.accountId]) { _, _ in Task { await refreshOnline() } }
        .onChange(of: phase) { _, now in if now == .active { Task { await refreshOnline() } } }
        .onChange(of: syncOn) { _, on in if on { Task { await refreshOnline() } } }
    }

    // MARK: - The screens

    /// The piece on the screen, or under the library. While several files are being added none of theirs shows its screen.
    private var shownPiece: OpenPiece? { adding.several && library.piece?.id != adding.before ? nil : library.piece }

    /// The piece whose PDF is not on this iPad, over the library alone.
    private var awayShown: AwayPrompt? {
        guard let away = library.away, away.reason.isAway, shownPiece == nil || sound.holds(shownPiece) else { return nil }
        return away
    }

    /// A piece's screen, by what the piece is; out of sight and of reach while the library stands over it, or another piece's (`aside`).
    private func screen(of piece: OpenPiece, aside: Bool) -> some View {
        let behind = aside || sound.holds(piece)
        // The screen keeps its shape under a dialog's keyboard, the library's here as its own (PolkaPieceFrame).
        return ZStack {
            Group {
                if piece.recording != nil {
                    PolkaRecordingScreen(piece: piece, details: details(of: entry(of: piece), on: piece)) { leave(piece) }
                } else if piece.isDocument {
                    PolkaPdfScreen(piece: piece, notes: notes(of: piece, covered: behind), details: details(of: entry(of: piece), on: piece),
                                   landing: landing(of: piece), landed: { landed(piece) }, settings: { windows.openSettings() },
                                   saved: saved) { leave(piece) }
                } else {
                    PolkaPieceScreen(piece: piece, panel: Self.samplePanel, details: details(of: entry(of: piece), on: piece), links: links(of: piece),
                                     assistant: PolkaAssistantLinks(consent: consent, open: openFromAssistant), asks: piece.file.map { stack.holds($0) } != true,
                                     landing: landing(of: piece), landed: { landed(piece) }, saved: saved) { leave(piece) }
                        // Its card read as it opens, so «Сведения о пьесе» has its key, metre and tempo, a
                        // piece whose line the library never showed too.
                        .task(id: piece.file) { if let file = piece.file { await facts.want(file) } }
                }
            }
            .modifier(PolkaRemembersPanels()).id(piece.id)
            if !aside { pieceDialogs(of: entry(of: piece), open: piece.id) { deleteOpen(piece, $0) }.environmentObject(facts) }
        }
        .modifier(PolkaReadOnlyHost(piece: piece, behind: behind))
        .opacity(behind ? 0 : 1)
        .disabled(behind) // Its buttons' keys too (⌘↩ sends the assistant's question), and a recording's wave draws no frames.
        .allowsHitTesting(!behind)
        .accessibilityHidden(behind)
    }

    private func awayScreen(_ away: AwayPrompt) -> some View {
        ZStack {
            PolkaPdfAwayScreen(away: away, details: details(of: entry(of: away.url)), settings: { windows.openSettings() },
                               find: { await away.find($0, in: library) }) { leaveAway() }
                .id(away.id)
            pieceDialogs(of: entry(of: away.url), open: nil) { deleteAway($0) }.environmentObject(facts)
        }
    }

    private var libraryScreen: some View {
        PolkaLibraryScreen(library: library, adding: adding, browser: browser, sound: sound, labels: labels,
                           arrive: { arrival in
                               arriving = labels.file(of: arrival.walk.place.project).map { PolkaLabelArriving(file: $0, arrival: arrival) }
                           },
                           signedIn: account.player != nil,
                           online: sync.online.count, getOnline: getOnline, delete: delete)
            .environmentObject(facts)
    }

    /// «Библиотека», over the piece as it stands; how it was opened from a label is over.
    private func leave(_ piece: OpenPiece) {
        (pieceAsking, arriving) = (nil, nil)
        pieceTold = nil
        open.leave(piece)
    }

    /// Pieces deleted from the library; the one that lies under it is closed first, so nothing writes its file back.
    private func delete(_ files: [URL]) {
        Task {
            if let open = library.piece?.file, files.contains(open) { await library.closeOpen() }
            sync.deleteHereAndOnline(files, account, library, syncOn: syncOn)
        }
    }

    /// The launch: the library read (after the walk's `-ml-screens-reset` has cleared it and `-ml-screens-copies` filled
    /// it, `-ml-screens-recording` or `-ml-screens-materials` put a recording in it, `-ml-screens-pdf-notes` a piece with
    /// a PDF, `-ml-screens-pdf-away` one whose PDF is not here and `-ml-screens-worked` a piece worked at), then the piece opened last.
    private func launch() async {
        open.saved = saved
        open.left = {
            await library.reload()
            await refreshOnline()
        }
        #if DEBUG
        if ScreensHook.active {
            await ScreensHook.start()
            await RecordingSeed.make(language: UIText.current.language)
            await PdfSeed.makeWithNotes(language: UIText.current.language)
            await PdfSeed.makeAway()
            await WorkedPieceSeed.make(language: UIText.current.language)
        }
        #endif
        await library.reload()
        // One that does not open leaves the library, which tells of a piece as it is touched, not at the launch.
        if await !library.reopenLast() { library.away = nil }
        launched = true
        #if DEBUG
        // The walk's PDF picked in «Добавить пьесу» (`-ml-screens-pdf`, `-ml-screens-pdf-file`) and its file from another app
        // (`-ml-screens-incoming`), once the library is on the screen.
        if ScreensHook.active {
            await PdfSeed.add(to: library)
            await RecordingSeed.arrive()
        }
        #endif
        await refreshOnline()
    }

    /// What the assistant's panel leads to outside the piece.
    private func openFromAssistant(_ way: PolkaAssistantLinks.Way) {
        switch way {
        case .signIn: windows.signIn(account)
        case .settings(let section): windows.openSettings(on: section)
        }
    }

    // MARK: - What a piece shows first

    /// The notes being read from PDFs; not observed here, for a page read changes nothing of the root.
    private var readings: PdfNotesReadings { browser.readings }

    /// A recording just added to it from outside, the PDF its notes were just read from, or what is told of a change it opened again after.
    private func landing(of piece: OpenPiece) -> PolkaPieceLanding? {
        if let recording = intake.landing, recording.file == piece.file { return .recording(recording.original) }
        return mainNotes.reopening.landing(of: piece) ?? readings.landing(of: piece)
    }

    private func landed(_ piece: OpenPiece) {
        intake.landed()
        readings.landed(piece)
        mainNotes.reopening.landed(piece)
    }

    /// The reading of the notes of a piece that is only a PDF, for its screen.
    private func notes(of piece: OpenPiece, covered: Bool) -> PolkaPdfNotes? {
        readings.reading(of: piece).map { reading in
            PolkaPdfNotes(reading: reading, covered: pieceAsking != nil || windows.isOpen || covered) { readings.show(piece, onNotes: $0, by: mainNotes.reopening) }
        }
    }

    // MARK: - The details of the piece on the screen

    /// The library's line of the piece on the screen; nil for one it has none for (not saved to a file).
    private func entry(of piece: OpenPiece) -> LibraryEntry? {
        piece.file.flatMap { entry(of: $0) }
    }

    private func entry(of file: URL) -> LibraryEntry? {
        library.entries.first { $0.url == file }
    }

    private func details(of entry: LibraryEntry?, on piece: OpenPiece? = nil) -> PolkaPieceDetails? {
        entry.map { // What is told is for the piece in view then alone.
            PolkaPieceDetails(title: $0.title, composer: $0.composer, told: piece == nil || piece?.id == pieceTold?.on ? pieceTold?.what : nil) {
                pieceAsking = .details
            }
        }
    }

    /// What the screen's «Ещё» opened over the piece of `entry`, `open` in music-core (nil for one whose PDF is away).
    @ViewBuilder private func pieceDialogs(of entry: LibraryEntry?, open: Int32?, delete: @escaping ([URL]) -> Void) -> some View {
        let text = UIText.of(library.language)
        if let asking = pieceAsking, let entry {
            switch asking {
            case .details:
                PolkaLibraryDetails(entry: entry, library: library, text: text, open: open,
                                    close: { pieceAsking = nil }, delete: { pieceAsking = .delete })
            case .delete:
                PolkaLibraryAskingDialog(asking: .delete([entry.url]), library: library, browser: browser, text: text,
                                         delete: delete, ask: { _ in pieceAsking = nil }, tell: { _ in })
            }
        }
    }

    /// The piece on the screen deleted from its details. It is discarded first, so nothing writes its file back once
    /// it has gone (`PieceFileKeeper.discard`); then it goes here and online as from the library, and its screen leaves.
    /// A file that would not go (still on the disk, where nothing writes it meanwhile) keeps the piece on the screen
    /// and the screen says so; the piece is saved again as before, and once now, for what the wait did not write.
    private func deleteOpen(_ piece: OpenPiece, _ files: [URL]) {
        PieceFileKeeper.discard(piece: piece.id)
        sync.deleteHereAndOnline(files, account, library, syncOn: syncOn) {
            let kept = files.first { FileManager.default.fileExists(atPath: $0.path) }
            if let kept {
                PieceFileKeeper.takeBack(piece: piece.id)
                Task { try? await ProjectFiles.save(piece: piece.id, to: kept) }
            }
            guard library.piece?.id == piece.id else { return }
            if kept != nil { tellNotDeleted() } else { library.piece = nil }
        }
    }

    private func tellNotDeleted() {
        library.showProblem(nil)
        pieceTold = (PolkaLibraryNotice(.notDeleted, UIText.of(library.language)).told, sound.seen)
    }

    // MARK: - The piece whose PDF is not on this iPad

    /// Its screen gives way to the library.
    private func leaveAway() {
        library.away = nil
        pieceAsking = nil
        pieceTold = nil
    }

    /// It deleted from its details, as from the library.
    private func deleteAway(_ files: [URL]) {
        sync.deleteHereAndOnline(files, account, library, syncOn: syncOn) {
            guard let away = library.away, files.contains(away.url) else { return }
            if FileManager.default.fileExists(atPath: away.url.path) { tellNotDeleted() } else { leaveAway() }
        }
    }

    // MARK: - The labels of the piece on the screen

    /// A piece's file was written as its screen went: its card is read again, and a piece whose labels changed on the
    /// screen counts in the catalogue as its file keeps it, once the library has read the file.
    private func saved(_ file: URL) {
        Task {
            await facts.want(file)
            guard labels.edited[file] != nil else { return }
            await library.reload()
            await labels.saved(file)
        }
    }

    /// What the piece's screen has of the labels: the catalogue, how the piece was opened from a label, «Все места
    /// «…»» and «К списку» (the library's list of the label, the piece left) and a place of another piece.
    private func links(of piece: OpenPiece) -> PolkaLabelLinks {
        PolkaLabelLinks(catalogue: labels, arrival: arriving.flatMap { $0.file == piece.file ? $0.arrival : nil },
                        list: { label in
                            browser.showLabels(label)
                            leave(piece)
                        }, open: openPlace)
    }

    /// A place of another piece opened from the piece on the screen («Следующее место с меткой», a place beside
    /// another): that piece opens in its place, at the label's place. A piece that does not open leaves this one on
    /// the screen, which says so.
    private func openPlace(_ arrival: PolkaLabelArrival) {
        guard let file = labels.file(of: arrival.walk.place.project) else { return }
        arriving = PolkaLabelArriving(file: file, arrival: arrival)
        PolkaSpeed.beginOpening()
        Task { await another.openFile(file, entry(of: file)?.title ?? "") }
    }

    private func refreshOnline() async {
        await sync.refresh(account, library, syncOn: syncOn)
    }

    /// «Загрузить сохранённые онлайн» (B-99): every piece saved online that is not here is kept here, then the library
    /// is read again.
    private func getOnline() {
        Task { await sync.getAllHere(account, library, syncOn: syncOn) }
    }
}
