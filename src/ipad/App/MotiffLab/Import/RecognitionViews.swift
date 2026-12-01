import SwiftUI

/// The library's marks for «Распознать ноты» for several pieces (version 0.5, experiment «Импорт папки»): the pieces picked
/// while choosing (nil when not choosing), a tap that picks or unpicks a piece, and what is happening to each piece's notes.
struct LibraryMarks {
    var chosen: Set<URL>?
    var toggle: (LibraryEntry) -> Void = { _ in }
    var status: (URL) -> RecognitionItem? = { _ in nil }
    /// While choosing (version 0.5.1): the player typed a piece's "title" or "composer" on its line; empty clears it.
    var rename: (LibraryEntry, String, String) -> Void = { _, _, _ in }
    /// «Выбрать» for a playlist (v1.7 p-4): every piece can be picked, not only one without notes, and none is typed over.
    var anyPiece = false

    /// Whether a piece can be picked while choosing.
    func pickable(_ entry: LibraryEntry) -> Bool {
        anyPiece || entry.withoutNotes
    }

    /// «Выбрать все»: every piece shown that can be picked, or none of them when all already are.
    static func all(_ chosen: Set<URL>, shown: [LibraryEntry]) -> Set<URL> {
        let pickable = Set(shown.filter(\.withoutNotes).map(\.url))
        return pickable.isSubset(of: chosen) ? chosen.subtracting(pickable) : chosen.union(pickable)
    }
}

private struct LibraryMarksKey: EnvironmentKey {
    static let defaultValue = LibraryMarks()
}

extension EnvironmentValues {
    var libraryMarks: LibraryMarks {
        get { self[LibraryMarksKey.self] }
        set { self[LibraryMarksKey.self] = newValue }
    }
}

/// A piece's recognition on its line (import-ipad-5-status): «в очереди», «распознаётся», «есть ноты», «не вышло: …», and
/// «есть ноты · стр. 3 не распознана» with «Повторить» for those pages only (v1.3 i-1b). While
/// it is read, a small bar of its pages and the page being read, «распознаётся · стр. 2 из 3», as on the web (v0.5.6, #533
/// section 1).
@MainActor
struct RecognitionTag: View {
    let item: RecognitionItem
    let text: UIText
    @ObservedObject private var queue = RecognitionQueue.shared

    init(item: RecognitionItem, text: UIText) {
        self.item = item
        self.text = text
    }

    var body: some View {
        HStack(spacing: CGFloat.ds("s-2")) {
            tag
            // The pages no engine read go again on their own, into these same notes (v1.3 i-1b), and why they did not last time.
            if item.state == .done, item.unread != nil {
                if let reason = item.reason, !reason.isEmpty {
                    Text(text.format("recognition.againWhy", reason))
                        .dsType(.caption)
                        .foregroundStyle(Color.ds("ink-2"))
                        .lineLimit(2)
                }
                Button(text["recognition.retry"]) { queue.retryUnread(item.file) }
                    .buttonStyle(DSButtonStyle(kind: .quiet))
                    .accessibilityHint(text["recognition.retryPagesHint"])
            }
        }
    }

    private var tag: some View {
        HStack(spacing: CGFloat.ds("s-1")) {
            switch item.state {
            case .queued: Circle().strokeBorder(Color.ds("ink-3")).frame(width: 8, height: 8)
            case .reading:
                if let progress = reading {
                    ProgressSegments(segments: progress.states.map { ProgressSegments.Segment(state: $0) }, denseAbove: 8)
                        .frame(width: 40)
                } else {
                    ProgressView().controlSize(.mini)
                }
            case .done: Icon(name: "check", size: CGFloat.ds("icon-s"))
            case .failed: EmptyView()
            }
            Text(words).lineLimit(1)
        }
        .font(DesignTokens.font(weight: 600, size: 12, relativeTo: .caption))
        .foregroundStyle(colour)
        .padding(.horizontal, CGFloat.ds("s-2"))
        .frame(minHeight: 22)
        .background(Color.ds("surface"), in: RoundedRectangle(cornerRadius: CGFloat.ds("r-xs")))
        .overlay(RoundedRectangle(cornerRadius: CGFloat.ds("r-xs")).strokeBorder(Color.ds("hairline")))
    }

    /// How far this piece is, while the batch reads it.
    private var reading: ScanProgress? {
        queue.progress.flatMap { $0.file == item.file ? $0.progress : nil }
    }

    private var words: String {
        switch item.state {
        case .failed: text.format("recognition.failedWhy", item.reason ?? "")
        case .reading where queue.job?.file == item.file:
            RecognitionTop.jobLine(queue.job?.status.progress ?? ScanProgress(pages: item.pages), text)
        case .done where item.unread != nil:
            text["recognition.state.done"] + " · " + RecognitionTop.unreadLine(item.unread ?? [], text)
        case .reading where reading?.current != nil:
            text.format("recognition.readingPage", String(reading?.current ?? 1), String(reading?.pages ?? 1))
        default: text["recognition.state." + item.state.rawValue]
        }
    }

    private var colour: Color {
        switch item.state {
        case .queued, .reading: .ds("ink-2")
        case .done: .ds("success")
        case .failed: .ds("danger")
        }
    }
}

/// Over the library: the batch's banner («Распознаю ноты: готово 2 из 8 › ещё около 10 минут», Пауза), and while the
/// player chooses, «Выбрано 8 пьес · 41 страница» with «Снять выбор» and «Распознать ноты».
struct RecognitionTop: View {
    @ObservedObject var queue: RecognitionQueue
    let text: UIText
    @Binding var chosen: Set<URL>?
    let entries: [LibraryEntry]
    /// The pieces the list shows now, which «Выбрать все» picks.
    var shown: [LibraryEntry] = []
    let recognise: () -> Void
    /// The scan job's pages and engines shown under the banner, on a tap (version 1.3).
    @State private var showsJob = false

    var body: some View {
        if let batch = queue.batch {
            banner(batch)
        }
        if let chosen {
            let picked = entries.filter { chosen.contains($0.url) }
            let pickable = shown.filter(\.withoutNotes)
            HStack(spacing: CGFloat.ds("s-4")) {
                if !pickable.isEmpty {
                    let all = pickable.allSatisfy { chosen.contains($0.url) }
                    Button {
                        self.chosen = LibraryMarks.all(chosen, shown: shown)
                    } label: {
                        HStack(spacing: CGFloat.ds("s-2")) {
                            CheckBox(on: all)
                            Text(text["recognition.selectAll"]).dsType(.body).foregroundStyle(Color.ds("ink"))
                        }
                        .frame(minHeight: CGFloat.ds("h-touch"))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(all ? .isSelected : [])
                }
                Text(chosenLine(picked))
                    .dsType(.bodyStrong)
                    .foregroundStyle(Color.ds("ink"))
                Spacer(minLength: CGFloat.ds("s-2"))
                Button(text["recognition.clear"]) { self.chosen = nil }
                    .buttonStyle(DSButtonStyle(kind: .quiet))
                // One recognition at a time (Andrei, 2026-11-25): none starts while the banner's goes on.
                Button(text["recognition.recognise"], action: recognise)
                    .buttonStyle(DSButtonStyle(kind: .primary))
                    .disabled(picked.isEmpty || queue.busy != nil)
            }
        }
    }

    /// The banner moves only as pages come back (v0.5.6, #533 section 1): a segment a piece, the one being read filled by its
    /// pages read; the piece and page being read, and about how long is left once a page is timed.
    private func banner(_ batch: RecognitionBatch) -> some View {
        let current = queue.running ? queue.progress : nil
        return VStack(spacing: 0) {
            HStack(spacing: CGFloat.ds("s-4")) {
                Text(headline(batch)).dsType(.bodyStrong).foregroundStyle(Color.ds("ink"))
                if !batch.finished && batch.stopped == nil, let reading = Self.reading(batch, current, minutes: queue.minutesLeft, text) {
                    if queue.job != nil {
                        Button {
                            showsJob.toggle()
                        } label: {
                            Text(reading).monospacedDigit().dsType(.label).foregroundStyle(Color.ds("ink-2"))
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint(text["scanJob.detailHint"])
                    } else {
                        Text(reading)
                            .monospacedDigit()
                            .dsType(.label)
                            .foregroundStyle(Color.ds("ink-2"))
                    }
                }
                Spacer(minLength: CGFloat.ds("s-2"))
                actions(batch)
            }
            .padding(.horizontal, CGFloat.ds("s-4"))
            .frame(minHeight: CGFloat.ds("h-touch"))
            if showsJob, let job = queue.job {
                ScanJobDetail(status: job.status, text: text)
                    .padding(.horizontal, CGFloat.ds("s-4"))
                    .padding(.bottom, CGFloat.ds("s-3"))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if !batch.finished {
                ProgressSegments(segments: Self.segments(batch, current), height: 3)
            }
        }
        .accessibilityElement(children: .contain)
        .background(Color.ds("surface"), in: RoundedRectangle(cornerRadius: CGFloat.ds("r-m")))
        .overlay(RoundedRectangle(cornerRadius: CGFloat.ds("r-m")).strokeBorder(Color.ds("hairline")))
        .clipShape(RoundedRectangle(cornerRadius: CGFloat.ds("r-m")))
        .dsShadow("shadow-menu")
    }

    /// What the picking row says: what to pick, what is picked, or that a recognition goes on and none starts meanwhile.
    private func chosenLine(_ picked: [LibraryEntry]) -> String {
        if let busy = queue.busy { return text.format("recognition.busy", busy.title) }
        if picked.isEmpty { return text["recognition.chooseHint"] }
        return text.format("recognition.chosenLine", text.count("recognition.pieces", picked.count)) + " · " + text.count("recognition.pages", picked.reduce(0) { $0 + $1.pages })
    }

    private func headline(_ batch: RecognitionBatch) -> String {
        if batch.finished {
            let read = text.format("recognition.finished", String(batch.read), String(batch.items.count))
            return batch.failed > 0 ? read + " · " + text.count("folderImport.notAdded", batch.failed) : read
        }
        if let stopped = batch.stopped { return text["recognition.stopped." + stopped] }
        if batch.paused { return text.format("recognition.pausedAt", String(batch.done), String(batch.items.count)) }
        // One piece, as «Распознать ноты» on a PDF sends it (Andrei, 2026-11-25): its title, the job open on a tap.
        if batch.items.count == 1, let only = batch.items.first { return text.format("recognition.runningOne", only.title) }
        // Each key is in one file: the line while reading is Import's own «recognition.running», the pieces done of all.
        return text.format("recognition.running", String(batch.done), String(batch.items.count))
    }

    /// «Пьеса 3 из 8 · страница 2 из 5 · ещё около 4 мин.», as the web's banner: the piece and page being read, then the time
    /// left once a page is timed; nil when there is neither.
    static func reading(_ batch: RecognitionBatch, _ current: (file: String, progress: ScanProgress)?, minutes: Int?, _ text: UIText) -> String? {
        var parts: [String] = []
        if let current, let index = batch.items.firstIndex(where: { $0.file == current.file }), let page = current.progress.current {
            parts.append(text.format("recognition.pieceOf", String(index + 1), String(batch.items.count)))
            parts.append(text.format("recognition.pageOf", String(page), String(current.progress.pages)))
        }
        // A scan job's server tells the seconds left (spec part 2a, «около 1 мин 40 с»), else the pages timed here.
        if let told = current?.progress.secondsLeft {
            parts.append(ScanProgress.about(seconds: told, text))
        } else if let minutes {
            parts.append(text.format("recognition.left", String(minutes)))
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// A piece read by a scan job (spec part 2a): «распознаётся · страница 3 из 5 · около 1 мин 40 с», the page after those
    /// every engine is done with (the last once all are) and the server's estimate; «Сервер распознавания просыпается…»
    /// before the job is sent to a server that is waking up.
    static func jobLine(_ progress: ScanProgress, _ text: UIText) -> String {
        if progress.waking { return progress.line(text) }
        let page = text.format("recognition.jobPage", String(progress.current ?? progress.pages), String(progress.pages))
        return progress.left(text).map { page + " · " + $0 } ?? page
    }

    /// «стр. 3, 5 не распознаны»: the pages no engine read, left out of the notes.
    static func unreadLine(_ pages: [Int], _ text: UIText) -> String {
        text.format(pages.count == 1 ? "recognition.unreadPage" : "recognition.unreadPages", pages.map(String.init).joined(separator: ", "))
    }

    /// A segment a piece: read (its notes or its reason back), being read with the share of its pages read, or waiting.
    static func segments(_ batch: RecognitionBatch, _ current: (file: String, progress: ScanProgress)?) -> [ProgressSegments.Segment] {
        batch.items.map { item in
            switch item.state {
            case .done, .failed: ProgressSegments.Segment(state: .done)
            case .reading:
                ProgressSegments.Segment(state: .current, filled: current.flatMap { $0.file == item.file ? Double($0.progress.done) / Double($0.progress.pages) : nil } ?? 0)
            case .queued: ProgressSegments.Segment(state: .waiting)
            }
        }
    }

    @ViewBuilder
    private func actions(_ batch: RecognitionBatch) -> some View {
        if batch.finished {
            if batch.failed > 0 {
                Button(text["recognition.retry"]) { queue.retryFailed() }.buttonStyle(DSButtonStyle(kind: .quiet))
            }
            Button(text["folderImport.done"]) { queue.stop() }.buttonStyle(DSButtonStyle(kind: .quiet))
        } else if batch.stopped == "signInAgain" {
            // An expired sign-in (v1.8 с-1): signing in again goes on, «Продолжить» alone would meet it again.
            Button(text["settings.signIn"]) { Task { await queue.signInAgainThenResume() } }.buttonStyle(DSButtonStyle(kind: .primary))
            Button(text["folderImport.stop"]) { queue.stop() }.buttonStyle(DSButtonStyle(kind: .quiet))
        } else if batch.paused || queue.interrupted {
            Button(text["folderImport.resume"]) { queue.resume() }.buttonStyle(DSButtonStyle(kind: .quiet))
            Button(text["folderImport.stop"]) { queue.stop() }.buttonStyle(DSButtonStyle(kind: .quiet))
        } else {
            Button {
                queue.pause()
            } label: {
                HStack(spacing: CGFloat.ds("s-1")) {
                    Icon(name: "pause", size: CGFloat.ds("icon-s"))
                    Text(text["folderImport.pause"])
                }
            }
            .buttonStyle(DSButtonStyle(kind: .quiet))
        }
    }
}

/// Where the PDFs would go: the scan server the player chose, whether it is Motiff Lab's (Pro, with a daily limit), and
/// whether the player may send to it now.
struct RecognitionOffer: Equatable {
    let address: URL
    let hosted: Bool
    let signedIn: Bool
    let pro: Bool
    /// Pages read today on Motiff Lab's server.
    let usedToday: Int

    var allowed: Bool { !hosted || (signedIn && pro) }
    var leftToday: Int { max(0, DailyPages.limit - usedToday) }

    @MainActor
    static func of(_ account: Account, defaults: UserDefaults = .standard) -> RecognitionOffer? {
        let hostedAddress = ScanServer.hosted(account)
        guard let address = ScanServer.shared.address(hosted: hostedAddress) else { return nil }
        let hosted = address == hostedAddress
        let used = hosted ? account.player.map { DailyPages.used(player: $0, defaults: defaults) } ?? 0 : 0
        return RecognitionOffer(address: address, hosted: hosted, signedIn: account.player != nil, pro: account.allows(.scan), usedToday: used)
    }
}

/// One consent for the batch (import-ipad-4-consent): how many pieces and pages, where the PDFs go (the server set in
/// Settings), how long it takes, what is left of today's limit on Motiff Lab's server, and what becomes of the notes. As on
/// one PDF, pressing «Распознать ноты» is the player's yes (issue #479 item 17).
struct RecogniseConsentSheet: View {
    let pieces: Int
    let pages: Int
    let offer: RecognitionOffer?
    let text: UIText
    let settings: () -> Void
    let send: () -> Void
    /// Each piece's pages, for the server's own estimate with «Четыре движка» (v1.5 i-7).
    var piecePages: [Int] = []
    @Environment(\.dismiss) private var dismiss
    /// How many minutes at most, as the scan server times its engines and its queue (`/health`, v1.5 i-7, the 1.4 plan's
    /// answer 9: the estimate before sending in the batch too); nil before it answers, or when it takes no jobs.
    @State private var timed: Int?
    @State private var asking = false

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-4")) {
            HStack(alignment: .firstTextBaseline, spacing: CGFloat.ds("s-2")) {
                Text(text["recognition.recognise"]).dsType(.title).foregroundStyle(Color.ds("ink")).accessibilityAddTraits(.isHeader)
                if offer?.hosted == true { ProTag() }
                Spacer()
                SheetCloseButton(text: text)
            }
            Text(text.count("recognition.pieces", pieces) + ", " + text.count("recognition.pages", pages))
                .font(DesignTokens.font(display: true, weight: 500, size: 24, relativeTo: .title2))
                .foregroundStyle(Color.ds("ink"))
            if let offer {
                if offer.allowed { facts(offer) } else { blocked(offer) }
            } else {
                line(text["recognition.where"], text["import.scanSetUp"])
                Button(text["import.scanSetUpLink"]) { dismiss(); settings() }.buttonStyle(DSButtonStyle(kind: .secondary))
            }
            HStack(spacing: CGFloat.ds("s-3")) {
                Spacer()
                Button(text["recognition.cancel"]) { dismiss() }.buttonStyle(DSButtonStyle(kind: .quiet))
                Button(text["recognition.recognise"]) {
                    dismiss()
                    send()
                }
                .buttonStyle(DSButtonStyle(kind: .primary))
                .disabled(offer?.allowed != true)
            }
        }
        .padding(CGFloat.ds("s-6"))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.ds("surface").ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .task { await time() }
    }

    /// Asks the scan server how long the pieces take there, with «Четыре движка» and nothing blocking the send.
    private func time() async {
        guard ScanServer.jobs, let offer, offer.allowed else { return }
        asking = true
        defer { asking = false }
        guard case .success(let server) = await ScanServer.health(offer.address), let seconds = server.seconds(pieces: piecePages.isEmpty ? [pages] : piecePages) else { return }
        timed = ScanHealth.minutes(seconds: seconds)
    }

    /// «Сколько ждать» for `pages`: «Не дольше 6 минут» once the server answers with `timed` minutes; meanwhile, while
    /// `asking`, that it is asked; else half a minute a page (E-scan-4).
    static func howLong(timed: Int?, asking: Bool, pages: Int, _ text: UIText) -> String {
        if let timed { return text.format("recognition.howLongJob", text.count("scanJob.minutes", timed)) }
        if asking { return text["recognition.howLongAsking"] }
        return text.format("recognition.howLongLine", String(DailyPages.minutes(pages)))
    }

    @ViewBuilder
    private func facts(_ offer: RecognitionOffer) -> some View {
        let local = ScanServer.isLocal(offer.address)
        // As a scan job (version 1.3), Motiff Lab's server keeps them until the iPad has fetched what was read, at most 24 hours.
        let hosted = ScanServer.jobs ? "recognition.whereHostedJob" : "recognition.whereHosted"
        line(text["recognition.where"], offer.hosted ? text[hosted] : text.format(local ? "recognition.whereHere" : "recognition.whereOwn", offer.address.host ?? offer.address.absoluteString))
        line(text["recognition.howLong"], Self.howLong(timed: timed, asking: asking, pages: pages, text))
        if offer.hosted {
            VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
                line(text["recognition.today"], text.format("recognition.todayLine", String(min(DailyPages.limit, offer.usedToday + pages)), String(DailyPages.limit)))
                ProgressView(value: Double(min(DailyPages.limit, offer.usedToday + pages)), total: Double(DailyPages.limit))
                    .tint(Color.ds("ink-2"))
                if pages > offer.leftToday {
                    Text(text.format("recognition.overLimit", String(offer.leftToday)))
                        .dsType(.caption)
                        .foregroundStyle(Color.ds("warning"))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        line(text["recognition.what"], text["recognition.whatLine"])
    }

    private func blocked(_ offer: RecognitionOffer) -> some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            Text(offer.signedIn ? text["scan.proPrompt"] : text["scan.signInPrompt"])
                .dsType(.body)
                .foregroundStyle(Color.ds("ink"))
                .fixedSize(horizontal: false, vertical: true)
            if !offer.signedIn {
                Button(text["settings.signIn"]) { dismiss(); settings() }.buttonStyle(DSButtonStyle(kind: .secondary))
            }
        }
    }

    private func line(_ label: String, _ value: String) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: CGFloat.ds("s-4")) {
                Text(label).dsType(.body).foregroundStyle(Color.ds("ink-2")).frame(width: 160, alignment: .leading)
                Text(value).dsType(.body).foregroundStyle(Color.ds("ink")).fixedSize(horizontal: false, vertical: true)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(label).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                Text(value).dsType(.body).foregroundStyle(Color.ds("ink")).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// The batch's sheet and its start over the library: the consent, then the queue; at launch, a batch left unfinished.
@MainActor
struct RecognitionLayer: ViewModifier {
    @Binding var chosen: Set<URL>?
    @Binding var consenting: Bool
    @ObservedObject var account: Account
    let entries: [LibraryEntry]
    let text: UIText
    let settings: () -> Void
    let reload: () async -> Void
    @ObservedObject var queue = RecognitionQueue.shared

    /// The PDF-only pieces picked.
    private var picked: [LibraryEntry] {
        entries.filter { chosen?.contains($0.url) == true && $0.withoutNotes }
    }

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $consenting) {
                RecogniseConsentSheet(pieces: picked.count, pages: picked.reduce(0) { $0 + $1.pages }, offer: RecognitionOffer.of(account), text: text, settings: settings, send: {
                    guard let offer = RecognitionOffer.of(account), offer.allowed else { return }
                    let items = picked.map { RecognitionItem(file: $0.url.lastPathComponent, title: $0.title, pages: max(1, $0.pages)) }
                    RecognitionQueue.shared.start(items, address: offer.address, hosted: offer.hosted)
                    chosen = nil
                }, piecePages: picked.map { max(1, $0.pages) })
            }
            .onChange(of: queue.revision) { _, _ in Task { await reload() } }
            .task {
                RecognitionQueue.shared.account = account
                RecognitionQueue.shared.restoreAndFollowJobs()
                ImportRunner.shared.added = { url in
                    guard let offer = RecognitionOffer.of(account), offer.allowed else { return }
                    Task { await RecognitionQueue.shared.append(url, address: offer.address, hosted: offer.hosted) }
                }
            }
    }
}

extension View {
    @MainActor
    func recognition(chosen: Binding<Set<URL>?>, consenting: Binding<Bool>, account: Account, entries: [LibraryEntry], text: UIText, settings: @escaping () -> Void, reload: @escaping () async -> Void) -> some View {
        modifier(RecognitionLayer(chosen: chosen, consenting: consenting, account: account, entries: entries, text: text, settings: settings, reload: reload))
    }
}

/// The line under the PDF's bar while its piece is recognised in the background by the library's recognition (Andrei,
/// 2026-11-25): how far it is, as the banner says it; «Ноты готовы» with «Открыть ноты» once the job is done, which the
/// screen answers by letting the piece go to have its notes written; why not, when it did not work.
struct BackgroundRecognitionLine: View {
    let item: RecognitionItem
    @ObservedObject var queue: RecognitionQueue
    let text: UIText
    /// The notes are being opened: the button waits.
    let opening: Bool
    let open: () -> Void

    var body: some View {
        if let words = Self.words(item, queue: queue, text: text) {
            HStack(spacing: CGFloat.ds("s-3")) {
                if Self.ready(item, queue: queue) {
                    Text(text["recognition.notesReady"]).dsType(.bodyStrong).foregroundStyle(Color.ds("ink"))
                    Spacer(minLength: CGFloat.ds("s-2"))
                    Button(text["recognition.openNotes"], action: open)
                        .buttonStyle(DSButtonStyle(kind: .primary, compact: true))
                        .disabled(opening)
                } else {
                    Text(text["recognition.background"]).dsType(.bodyStrong).foregroundStyle(Color.ds("ink"))
                    Text(words)
                        .monospacedDigit()
                        .dsType(.label)
                        .foregroundStyle(Color.ds(item.state == .failed ? "danger" : "ink-2"))
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    if queue.batch?.stopped == "signInAgain" {
                        Button(text["settings.signIn"]) { Task { await queue.signInAgainThenResume() } }
                            .buttonStyle(DSButtonStyle(kind: .primary, compact: true))
                    }
                }
            }
            .padding(.horizontal, CGFloat.ds("s-4"))
            .frame(minHeight: CGFloat.ds("h-touch"))
            .background(Color.ds("surface"), in: RoundedRectangle(cornerRadius: CGFloat.ds("r-m")))
            .overlay(RoundedRectangle(cornerRadius: CGFloat.ds("r-m")).strokeBorder(Color.ds("hairline")))
            .dsShadow("shadow-menu")
            .accessibilityElement(children: .combine)
        }
    }

    /// The piece's notes are read (by its scan job or otherwise) and wait for the screen to let the piece go.
    static func ready(_ item: RecognitionItem, queue: RecognitionQueue) -> Bool {
        item.state == .reading && queue.awaiting == item.file
    }

    /// What the line says: why the notes were not read, the batch paused, how far the job is, or that it is being read;
    /// nil once the notes are in.
    static func words(_ item: RecognitionItem, queue: RecognitionQueue, text: UIText) -> String? {
        switch item.state {
        case .done: return nil
        case .failed: return text.format("recognition.backgroundFailed", item.reason ?? text["pdf.readNone"])
        case .queued, .reading:
            // Stopped by the app, it says why, as the library's banner does, where «Продолжить» goes on.
            if let stopped = queue.batch?.stopped { return text["recognition.stopped." + stopped] }
            if let batch = queue.batch, batch.paused { return text.format("recognition.pausedAt", String(batch.done), String(batch.items.count)) }
            if let current = queue.progress, current.file == item.file { return RecognitionTop.jobLine(current.progress, text) }
            return text["import.scanBusy"]
        }
    }
}

/// A scan job's pages and the engines on each, as its server last told them (spec part 2a: «подробно, по нажатию»).
struct ScanJobDetail: View {
    let status: ScanJobStatus
    let text: UIText

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
            ForEach(status.pages, id: \.page) { page in
                HStack(alignment: .firstTextBaseline, spacing: CGFloat.ds("s-3")) {
                    Text(text.format("scanJob.page", String(page.page))).dsType(.label).foregroundStyle(Color.ds("ink"))
                    Text(Self.engines(page, text)).dsType(.caption).foregroundStyle(Color.ds("ink-2")).fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// «homr: прочитал · copisteria: читает · …», in the engines' order.
    static func engines(_ page: ScanJobStatus.Page, _ text: UIText) -> String {
        ScanJobs.ordered(page.engines.keys).map { text.format("scanJob.engine", $0, text["scanJob.state." + (page.engines[$0] ?? "waiting")]) }.joined(separator: " · ")
    }
}
