import SwiftUI

/// The library of «Полка» (brief 4.1, 6.8.2, 6.8.7; kit rules «Области» and «Библиотека: плотный список»; canvas L2-01…L2-06,
/// IN-42…IN-45, B-58–B-61, B-99, B-143), on `ground`. In landscape its column of sections (304 wide, `surface-2`) beside the
/// list; in portrait the list takes the width, with the sections most gone to as tabs over it, and «Разделы» opens the
/// column over it from the leading edge (P-05); narrower than 640 (Split View, Slide Over), and at the accessibility text
/// sizes, the rows are compact, and in a narrow window the filters wait behind «Отбор» (L2-04). Over the list stands
/// PolkaLibraryTop. Under it: the first-launch page while the library is empty (B-99), the pieces opened last by when
/// (IN-42), «Классика» (IN-45), the pieces (L2-01, B-60) or nothing found (B-143), with the pieces the app carries under a
/// small library (L2-03); at the foot the strip of the piece opened last (PolkaLibraryOpenBar), whose sound goes on here
/// (`sound`). Each row's «⋯» offers its details, a playlist, a tag and the deleting, the dialogs the pieces chosen get. A
/// tap opens a piece on its screen (the root shows it); one with nothing to show is told so. «Добавить пьесу» (B-26), the
/// files not added (B-139), «Сведения о пьесе» (B-61) and what the library asks (`PolkaLibraryAsking`: a confirmation, a
/// name, what to do to the pieces chosen) are dialogs over it. «Метки приёмов» (T-03) shows the labels and their places in
/// the list's place (PolkaLibraryLabels), with its own dialogs (`PolkaLibraryLabelAsking`) and a notice with «Вернуть»
/// after a label is renamed or deleted; «Мои наблюдения» (B-155) shows the musician's own (PolkaLibraryObservations, with
/// its host).
struct PolkaLibraryScreen: View {
    /// Whether a piece's line is worth opening, by what the library knows of it before it is read: not one known to hold
    /// neither notes nor a PDF, unless it is its recording alone.
    static func mayOpen(_ summary: PieceSummary?) -> Bool {
        guard let summary, !summary.hasNotes else { return true }
        return summary.isRecordingOnly || summary.document || summary.originals.contains(where: \.isDocument)
    }

    @ObservedObject var library: LibraryModel
    @ObservedObject var adding: PolkaLibraryAdding
    @ObservedObject var browser: PolkaLibraryBrowser
    @ObservedObject var sound: PolkaLibrarySound
    /// The labels of приёмы across the library, and a piece opened from one of them (the root's).
    let labels: LabelCatalogue
    let arrive: (PolkaLabelArrival) -> Void
    let signedIn: Bool
    let online: Int
    let getOnline: () -> Void
    /// Pieces deleted here and online (the root's sync).
    let delete: ([URL]) -> Void

    @EnvironmentObject private var windows: PolkaAccountWindows
    @State private var choosingWay = false
    /// The way chosen in «Добавить пьесу», and Files open for it.
    @State private var way = PolkaLibraryWay.notes
    @State private var picking = false
    @State private var details: LibraryEntry?
    @State private var sectionsOpen = false
    @State private var notice: PolkaLibraryNotice?
    /// The notice's (i) is open: it stays until the (i) is closed or the next notice comes (E-pupitr-lib-1).
    @State private var noticeRead = false
    @State private var asking: PolkaLibraryAsking?
    /// What «Метки приёмов» asks: its labels to rename or delete, or the question before one goes.
    @State private var labelAsking: PolkaLibraryLabelAsking?
    /// The screen wider than high, measured under the keyboard too: the keyboard takes the list's room, and a portrait
    /// library whose search is typed must not turn into the landscape one.
    @State private var wideScreen: Bool?
    /// The screen narrower than 640 (kit rules, «Ширины»), measured as `wideScreen` is.
    @State private var narrowScreen = false
    /// The list has less room than the rows' columns need, measured as `wideScreen` is.
    @State private var narrowList = false
    /// Whether the row of the piece opened last is in view.
    @State private var openRow = PolkaLibraryOpenRow()
    @Environment(\.dynamicTypeSize) private var typeSize

    private var text: UIText { UIText.of(library.language) }

    var body: some View {
        GeometryReader { proxy in
            let wide = wideScreen ?? (proxy.size.width > proxy.size.height)
            HStack(spacing: 0) {
                if wide {
                    // The column keeps its shape under the keyboard of the search, which lies over its foot: it is not
                    // squeezed into the room the keyboard leaves while the words are typed.
                    PolkaLibrarySections(library: library, browser: browser, text: text, ask: { asking = $0 })
                        .frame(width: PolkaSize.librarySidebar)
                        .ignoresSafeArea(.keyboard, edges: .bottom)
                }
                main(wide: wide)
            }
            .overlay(alignment: .leading) { if !wide && sectionsOpen { portraitSections } }
            .overlay(alignment: .bottom) { noticeView }
            .overlay { dialogs }
        }
        .background {
            PolkaColor.ground
                .onGeometryChange(for: Bool.self) { $0.size.width > $0.size.height } action: { wideScreen = $0 }
                .onGeometryChange(for: Bool.self) { $0.size.width < PolkaLibraryMeasure.narrow } action: { narrowScreen = $0 }
                .onGeometryChange(for: Bool.self) { Self.narrowList($0.size) } action: { narrowList = $0 }
                .ignoresSafeArea()
        }
        .polkaPopoverHost()
        .modifier(PolkaLibraryObservationsHost(text: text))
        .fileImporter(isPresented: $picking, allowedContentTypes: way.types, allowsMultipleSelection: true) { result in
            add(result, as: way)
        }
        .onChange(of: library.query.search) { _, _ in browser.searched() }
        .onChange(of: windows.welcome) { _, welcome in if let welcome { tell(.signedIn(welcome)) } }
        .onChange(of: library.failure) { _, failure in
            guard case .deleteFailed(let title) = failure else { return }
            library.showProblem(nil)
            tell(.notDeleted(title))
        }
        .onAppear {
            PolkaSpeed.untilDrawn(PolkaSpeed.libraryFirstFrame)
            // The score's page for the piece to be opened, made once the library is drawn (ScorePageSpare).
            ScorePageSpare.prepareAfterDrawing()
        }
    }

    private func main(wide: Bool) -> some View {
        let edge = wide ? PolkaSpace.xxl : PolkaSpace.lg
        return VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            // In landscape «Метки приёмов» and «Мои наблюдения» have their own titles.
            if !wide || browser.searches {
                PolkaLibraryTop(library: library, browser: browser, wide: wide, narrow: narrowScreen, title: title,
                                count: browser.searches && !(library.entries.isEmpty && browser.listsPieces) ? browser.shownCount : nil, text: text,
                                sections: { sectionsOpen = true }, add: { choosingWay = true }, ask: { asking = $0 })
                    .padding(.horizontal, edge)
            }
            content(edge: edge)
        }
        .padding(.top, PolkaSpace.md)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .overlay(alignment: .bottom) {
            if let last = openEntry {
                PolkaLibraryOpenBar(entry: last, sounding: sound.holds(library.piece), row: openRow, text: text, pause: sound.pause) { open(last) }
            }
        }
    }

    /// The piece opened last, while the library has it: its strip stands at the foot, and the list ends above it.
    private var openEntry: LibraryEntry? {
        browser.open.flatMap { file in library.entries.first { $0.url == file } }
    }

    /// The room the strip takes from what is not a list with a row of the piece in it.
    private var stripRoom: CGFloat { openEntry == nil ? 0 : PolkaSize.libraryOpenBar }

    @ViewBuilder private func content(edge: CGFloat) -> some View {
        if browser.labelsShown {
            let last = library.recentItems.first?.entry
            PolkaLibraryLabels(browser: browser, catalogue: labels, titled: wideScreen ?? true, narrow: narrowScreen, text: text,
                               open: openPlace, edit: { labelAsking = .all },
                               last: last.map { entry in PolkaAction(title: text.format("polkaLibrary.labels.none.open", entry.title)) { open(entry) } })
                .padding(.horizontal, edge)
                .padding(.bottom, stripRoom)
        } else if browser.observationsShown {
            PolkaLibraryObservations(titled: wideScreen ?? true, text: text)
                .padding(.horizontal, edge)
                .padding(.bottom, stripRoom)
        } else if browser.classicsShown {
            ScrollView {
                starters(PolkaLibraryStarters.byComposer(StarterPieces.all, language: text.language), .classics)
                    .padding(.horizontal, edge)
                    .padding(.bottom, PolkaSpace.xxl)
            }
            .contentMargins(.bottom, stripRoom, for: .scrollContent)
        } else if library.entries.isEmpty {
            ScrollView {
                VStack(alignment: .leading, spacing: PolkaSpace.lg) {
                    starters(StarterPieces.all, .first)
                    PolkaLibraryFirstWays(signedIn: signedIn, online: online, text: text,
                                          add: { choosingWay = true }, getOnline: getOnline)
                }
                .padding(.horizontal, edge)
                .padding(.vertical, PolkaSpace.lg)
            }
        } else if browser.recentShown {
            pieces(PolkaLibraryList.recent(library.recentItems, now: Date(), calendar: .current), edge: edge)
        } else if browser.list.found == 0 && library.query.narrows {
            PolkaLibraryNothingFound(query: library.query, withoutFilters: browser.list.withoutFilters, text: text,
                                     clearFilters: browser.clearFilters)
            Spacer(minLength: 0)
        } else {
            pieces(browser.list, edge: edge)
                // Another section, order, search or composer begins from its top.
                .id([title, library.query.sort.rawValue, library.query.search, library.query.composer ?? ""])
        }
    }

    private func pieces(_ list: PolkaLibraryList, edge: CGFloat) -> some View {
        PolkaLibraryPieces(list: list, compact: compact, edge: edge, text: text, open: openEntry?.url, openRow: openRow,
                           act: { browser.chosen == nil ? open($0) : browser.tick($0) }, more: more, chosen: browser.chosen) {
            let others = StarterPieces.all.filter { library.copy(of: $0) == nil }
            if !browser.recentShown && library.entries.count < StarterPieces.all.count && !library.query.narrows && !others.isEmpty {
                starters(others, .more)
            }
        }
    }

    private func starters(_ pieces: [StarterPiece], _ place: PolkaLibraryStarters.Place) -> some View {
        PolkaLibraryStarters(pieces: pieces, place: place, compact: compact, copy: { library.copy(of: $0) }, open: openEntry?.url, openRow: openRow,
                             text: text, act: openStarter)
    }

    /// Whether a screen of `size` leaves the list under 640 (kit rules, «Ширины»), the column of sections beside it counted:
    /// a window 700 wide and lower than that has no room for a title beside the rows' columns.
    static func narrowList(_ size: CGSize) -> Bool {
        size.width - (size.width > size.height ? PolkaSize.librarySidebar : 0) < PolkaLibraryMeasure.narrow
    }

    /// Whether the rows are compact: a narrow list, or words too large for the columns.
    private var compact: Bool { narrowList || typeSize.isAccessibilitySize }

    /// What a row's «⋯» offers (kit rules, «Справа»): «Сведения о пьесе», «Добавить в плейлист» while the playlists can
    /// change, «Поставить тег», «Удалить пьесу…», each the dialog it opens from elsewhere.
    private func more(_ entry: LibraryEntry) -> [PolkaAction] {
        var actions = [PolkaAction(title: text["polkaLibrary.details"]) { details = entry }]
        if library.playlistsEditable {
            actions.append(PolkaAction(title: text["polkaLibrary.choose.playlist"]) { asking = .playlistPieces([entry.url]) })
        }
        actions.append(PolkaAction(title: text["polkaLibrary.choose.tag"]) { asking = .tagPieces([entry.url]) })
        actions.append(PolkaAction(title: text["polkaLibrary.delete.ask"]) { asking = .delete([entry.url]) })
        return actions
    }

    /// The section shown: «Недавние», «Все пьесы», «Классика», or the tag or playlist the pieces are narrowed to.
    private var title: String {
        if browser.labelsShown { return text["polkaLibrary.labels"] }
        if browser.observationsShown { return text["polkaLibrary.observations"] }
        if browser.classicsShown { return text["polkaLibrary.classics"] }
        if library.entries.isEmpty { return text["polkaLibrary.all"] }
        if browser.recentShown { return text["polkaLibrary.recent"] }
        if let selection = browser.shownSelection { return selection.name }
        if let tag = browser.onlyTag { return text.format("polkaLibrary.title.tag", tag) }
        if let playlist = browser.onlyPlaylist { return playlist }
        return text["polkaLibrary.all"]
    }

    /// The column over the list in portrait, on the scrim; a section chosen or a touch outside closes it.
    private var portraitSections: some View {
        ZStack(alignment: .leading) {
            PolkaColor.scrim.ignoresSafeArea().onTapGesture { sectionsOpen = false }.accessibilityHidden(true)
            PolkaLibrarySections(library: library, browser: browser, text: text, ask: { asking = $0 }, chosen: { sectionsOpen = false })
            .frame(width: PolkaSize.librarySidebar)
            .polkaShadow(PolkaShadow.dialog)
            .accessibilityAddTraits(.isModal)
            .accessibilityAction(.escape) { sectionsOpen = false }
        }
    }

    @ViewBuilder private var dialogs: some View {
        if let labelAsking {
            PolkaLibraryLabelAskingDialog(asking: labelAsking, catalogue: labels, text: text, ask: { self.labelAsking = $0 }, edit: editLabels)
        } else if let asking {
            PolkaLibraryAskingDialog(asking: asking, library: library, browser: browser, text: text, delete: delete,
                                     ask: { self.asking = $0 }, tell: tell)
        } else if choosingWay {
            PolkaLibraryAddDialog(text: text, close: { choosingWay = false }) { chosen in
                choosingWay = false
                // A video is picked in the system's picker of «Фото» and only its sound is taken (PolkaIntake).
                guard chosen != .video else { return PolkaIntake.shared.pickVideo() }
                way = chosen
                picking = true
            }
        } else if let pdf = adding.notAdded?.pdf {
            PolkaPdfNotAddedDialog(file: pdf, text: text, another: {
                adding.notAdded = nil
                way = .pdf
                picking = true
            }, close: { adding.notAdded = nil })
        } else if let report = adding.notAdded {
            PolkaNotAddedDialog(report: report, text: text) { adding.notAdded = nil }
        } else if let entry = details {
            PolkaLibraryDetails(entry: entry, library: library, text: text, open: isOpen(entry.url) ? library.piece?.id : nil, close: { details = nil }, delete: {
                details = nil
                asking = .delete([entry.url])
            })
            .id(entry.url)
        }
    }

    @ViewBuilder private var noticeView: some View {
        if let notice {
            PolkaNotice(text: notice.text, detail: notice.detail,
                        action: notice.undo.map { step in PolkaAction(title: text["polkaPiece.bringBack"]) { bringLabelsBack(step) } }) { read in
                noticeRead = read
                if !read { expire(notice) }
            }
            .padding(PolkaSpace.lg)
            .padding(.bottom, stripRoom)
            .frame(maxWidth: PolkaMeasure.dialogWidth)
            .id(notice.id)
        }
    }

    // MARK: - Opening and adding

    /// Whether the piece of `file` is open under the library, sounding.
    private func isOpen(_ file: URL?) -> Bool { file != nil && file == library.piece?.file }

    /// A piece opened on its screen where it was left, the one that sounds under the library as it stands; one with neither notes nor a PDF nor a recording, or one that did
    /// not open, is told.
    private func open(_ entry: LibraryEntry) {
        if isOpen(entry.url) { sound.comeBack() } else { openAnew(entry) }
    }

    private func openAnew(_ entry: LibraryEntry) {
        guard Self.mayOpen(library.summaries[entry.url]) else { return tell(.noNotes(entry.title)) }
        PolkaSpeed.beginOpening()
        Task {
            library.showProblem(nil)
            await library.openProject(entry.url)
            settled(entry.title)
        }
    }

    /// A place of a label opened from its list (or two of them side by side): the root is told how the piece is
    /// opened, and the piece opens as from its row, the one that sounds under the library anew.
    private func openPlace(_ arrival: PolkaLabelArrival) {
        guard let file = labels.file(of: arrival.walk.place.project), let entry = library.entries.first(where: { $0.url == file }) else { return }
        arrive(arrival)
        openAnew(entry)
    }

    /// A label renamed or deleted in every piece, told with «Вернуть»; a refusal is told in its own words.
    private func editLabels(_ edit: LabelFiles.Edit) {
        labelAsking = nil
        Task {
            // Its labels are written into its file, past the piece open under the library.
            await library.closeOpen()
            do {
                let step = try await PolkaLibraryLabelEdit.apply(edit, in: labels)
                if case .rename = edit { tell(.labelRenamed(step)) } else { tell(.labelDeleted(step)) }
            } catch {
                tellLabelsKept(error)
            }
        }
    }

    /// The labels stayed as they were: said in music-core's or the disk's own words.
    private func tellLabelsKept(_ error: Error) {
        tell(.labelsKept((error as? ProjectError)?.message ?? error.localizedDescription))
    }

    /// «Вернуть» of a label renamed or deleted: the step taken back in every piece, and said.
    private func bringLabelsBack(_ step: LabelFiles.Step) {
        notice = nil
        Task {
            await library.closeOpen()
            do {
                try await PolkaLibraryLabelEdit.undo(step, in: labels)
                tell(.labelsBack)
            } catch {
                tellLabelsKept(error)
            }
        }
    }

    /// A piece the app carries: added with the tag «Классика» (or its copy here found) and opened.
    private func openStarter(_ starter: StarterPiece) {
        guard !isOpen(library.copy(of: starter)) else { return sound.comeBack() }
        PolkaSpeed.beginOpening()
        Task {
            library.showProblem(nil)
            await library.openStarter(starter, tag: text["polkaLibrary.starter.tag"])
            settled(starter.title.of(text.language))
        }
    }

    /// After an opening: a PDF that cannot be read now, or a failure, is said; one not on this iPad has its screen (PD-03).
    private func settled(_ title: String) {
        if let away = library.away {
            guard !away.reason.isAway else { return }
            library.away = nil
            tell(.pdfUnread(title))
        } else if let problem = library.failure {
            library.showProblem(nil)
            tell(.notOpened(PolkaNotAdded.reason(problem, nil)))
        }
    }

    private func add(_ result: Result<[URL], Error>, as way: PolkaLibraryWay) {
        switch result {
        case .success(let urls):
            Task { await adding.add(urls, as: way, to: library) }
        case .failure:
            tell(.notPicked)
        }
    }

    /// A notice over the list for the kit's time, or until the next while VoiceOver runs, and said aloud with what
    /// its (i) holds.
    private func tell(_ what: PolkaLibraryNotice.What) {
        let shown = PolkaLibraryNotice(what, text)
        notice = shown
        noticeRead = false
        UIAccessibility.post(notification: .announcement,
                             argument: [shown.text, shown.detail].compactMap { $0 }.joined(separator: ". "))
        expire(shown)
    }

    /// Takes the notice off after the kit's time, unless another has come or its (i) is being read (E-pupitr-lib-1).
    private func expire(_ shown: PolkaLibraryNotice) {
        guard let seconds = PolkaNotice.shownFor else { return }
        Task {
            try? await Task.sleep(for: .seconds(seconds))
            if notice?.id == shown.id && !noticeRead { notice = nil }
        }
    }
}
