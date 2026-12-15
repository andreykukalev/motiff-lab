import Foundation

// The old interface's words for what Import's kept types tell by a code, and its old API by words (v2.0 stage 0,
// docs/v20-kept-layer.md): it goes with `UIText` at the cutover, and no kept type reads it.

extension ScanProblem {
    /// What the player is told, in `text`'s language.
    func text(_ text: UIText) -> String {
        connectionText(text) ?? readingText(text)
    }

    /// The words for a problem of reaching the server or the player's account; nil for the others.
    private func connectionText(_ text: UIText) -> String? {
        switch self {
        // In the interface's language, as every problem here (v1.5 r-2b: these three were in English only).
        case .notAScanServer: text["scan.notAServer"]
        // Motiff Lab's server is not the player's to start or set; their own is, in «Для проверки» (v1.13 plan item 4).
        case .unreachable(let address) where ScanServer.isOwn(address):
            text.format("scan.unreachable", address.absoluteString) + " " + text["scan.whereAddress"]
        case .unreachable: text["scan.unreachableHosted"]
        case .slow: text["transcribe.tooLong"]
        case .signIn: text["scan.signIn"]
        case .signInAgain: text["account.signInAgain"]
        case .offline: text["scan.offline"]
        case .signInUnavailable: text["scan.signInUnavailable"]
        case .needsPro: text["scan.needsPro"]
        default: nil
        }
    }

    /// The words for a problem with the file, its pages or what was read; "" for the connection's (`connectionText`).
    private func readingText(_ text: UIText) -> String {
        switch self {
        case .tooLarge: text["import.scanTooLarge"] + " " + text["import.scanTooLargeTip"]
        case .tooManyPages(let pages): text.format("scan.tooManyPages", String(pages), String(ScanParts.mostPages))
        case .server(let message): message
        case .engineMissing(let engine): text.format("scan.engineMissing", engine)
        case .unreadableAnswer: text["scan.unreadable"]
        case .unreadablePdf: text["pdf.unreadable"]
        case .noneRead: text["pdf.readNone"]
        case .notJoined: text["import.scanPagesNotJoined"]
        case .noJobs: text["scanMarked.noJobs"]
        case .marksNotRead(let pages): text.format("scanMarked.notRead", pages.map(String.init).joined(separator: ", "))
        case .fileMissing: text["recognition.failMissing"]
        case .onPage(let page, let problem): text.format("scan.pageFailed", String(page), problem.text(text))
        default: ""
        }
    }

    /// The problem with the app's own reasons said in `text`'s words, as the server's are (`.server`): the values the old
    /// interface kept; the others as they are.
    func said(_ text: UIText) -> ScanProblem {
        switch self {
        case .engineMissing, .unreadableAnswer, .unreadablePdf, .noneRead, .notJoined, .noJobs, .marksNotRead, .fileMissing, .onPage:
            .server(self.text(text))
        case .notAScanServer, .unreachable, .signIn, .signInAgain, .offline, .signInUnavailable, .needsPro, .tooLarge, .tooManyPages, .server, .slow, .stopped:
            self
        }
    }

    /// The problem as one page of a PDF read a page a request met it, in `text`'s words: the server's own words say which page.
    func onPage(_ page: Int, _ text: UIText) -> ScanProblem {
        on(page: page).said(text)
    }
}

extension ScanProgress {
    /// «Страница 3 из 8», or that all are read; «Сервер распознавания просыпается…» while a job's server wakes.
    func line(_ text: UIText) -> String {
        if waking { return text["scan.waking"] }
        return current.map { text.format("scan.pageOf", String($0), String(pages)) } ?? text.format("scan.allRead", String(pages))
    }

    /// The line, and about how long is left once a page has been timed: as the server tells it for a scan job.
    func caption(_ text: UIText) -> String {
        left(text).map { line(text) + " · " + $0 } ?? line(text)
    }

    /// About how long is left: «около 1 мин 40 с» as a scan job's server tells it (spec part 2a), else «ещё около 4 мин.»
    /// from the pages timed here; nil when neither is known.
    func left(_ text: UIText) -> String? {
        if let secondsLeft { return Self.about(seconds: secondsLeft, text) }
        return minutesLeft.map { text.format("recognition.left", String($0)) }
    }

    /// «около 1 мин 40 с», «около 40 с», «около 12 мин»: the seconds rounded up to ten, at least ten; from ten minutes on,
    /// whole minutes, rounded up.
    static func about(seconds: Int, _ text: UIText) -> String {
        let tens = max(10, (seconds + 9) / 10 * 10)
        if tens >= 600 { return text.format("scan.aboutMinutes", String((tens + 59) / 60)) }
        if tens < 60 { return text.format("scan.aboutSeconds", String(tens)) }
        let rest = tens % 60
        return rest == 0 ? text.format("scan.aboutMinutes", String(tens / 60)) : text.format("scan.aboutMinutesSeconds", String(tens / 60), String(rest))
    }
}

extension ScanJobPlan {
    /// «4 страницы прочитаны на iPad. 2 страницы отправим на распознавание, около 3 минут.»
    func line(_ text: UIText, minutes: Int?) -> String {
        var parts: [String] = []
        if !device.isEmpty { parts.append(text.count("scanJob.readHere", device.count)) }
        if !server.isEmpty {
            let about = minutes.map { text.format("scanJob.about", text.count("scanJob.minutes", $0)) } ?? ""
            parts.append(text.count("scanJob.toServer", server.count) + about + ".")
        }
        return parts.joined(separator: " ")
    }
}

extension ScanServer {
    /// The line before sending (0035 section 6) in `text`'s words; nil when the file is not a PDF or the server takes no jobs.
    static func jobPlanLine(data: Data?, address: URL?, text: UIText) async -> String? {
        await jobPlan(data: data, address: address).map { $0.plan.line(text, minutes: $0.minutes) }
    }
}

extension ScanMarkedPages.Plan {
    /// «2 страницы прочитаны на iPad.»: the pages read here, as a scan job's line says them; empty when none is.
    func hereLine(_ text: UIText) -> String {
        here.line(text, minutes: nil)
    }
}

extension ScanMarkedPages {
    /// The pages of `plan` read again, a problem said in `text`'s words as the old interface kept it (`ScanProblem.said`).
    static func read(_ plan: ScanMarkedPages.Plan, pdf data: Data, to target: Result<ScanTarget, ScanProblem>, job: RecognitionJob, text: UIText) async -> Result<ScanMarkedPages.Reading, ScanProblem> {
        await read(plan, pdf: data, to: target, job: job).mapError { $0.said(text) }
    }
}

extension ScanPageAgain {
    /// The pages read again with music-core writing in `text`'s language, a problem said in its words as the old interface
    /// kept it (`ScanProblem.said`).
    static func read(
        _ unread: [Int], read: [Int], pages: Int, file url: URL, pdf data: Data, to target: ScanTarget, job: RecognitionJob, text: UIText
    ) async -> Result<Outcome, ScanProblem> {
        await self.read(unread, read: read, pages: pages, file: url, pdf: data, to: target, job: job, language: text.language).mapError { $0.said(text) }
    }
}

extension UIText: RecognitionWords {
    /// A scan's problem, or why the PDF could not be read where it lies, in these words; the system's for another error.
    func reason(_ problem: Error) -> String {
        (problem as? ScanProblem)?.text(self) ?? awayReason(problem) ?? problem.localizedDescription
    }
}

extension RecognitionQueue {
    /// The piece's project file written with the notes read, a reason in `text`'s words; why not, or nil.
    static func write(_ file: String, to url: URL, project id: String?, text: UIText) async -> RecognitionFailure? {
        await write(file, to: url, project: id, words: text)
    }
}

extension RecordingPiece {
    /// The new piece's project file in `text`'s language, or why there is none in its words.
    static func make(_ picked: URL, text: UIText) async -> Result<URL, ProjectError> {
        await make(picked, language: text.language).mapError { $0.error(text) }
    }
}

extension RecordingPiece.Failure {
    /// The failure as the project error the old interface says (`ProjectError.message`).
    func error(_ text: UIText) -> ProjectError {
        switch self {
        case .unopened(let said): ProjectError(message: said ?? text["originals.unreadable"])
        case .soundNotKept: ProjectError(message: text["sources.sheet.soundNotKept"])
        case .notSaved(let error): error
        }
    }
}

extension PhotoPiece {
    /// A picture made a piece in `text`'s language, or why not in its words.
    static func make(image url: URL, text: UIText) async -> Result<URL, ProjectError> {
        await make(image: url, language: text.language).mapError { failure -> ProjectError in
            guard case .notMade(let error) = failure else { return ProjectError(message: text["originals.unreadable"]) }
            return error
        }
    }
}

extension PageWarning {
    func text(_ text: UIText) -> String {
        let key = dark && blurry ? "photos.warnDarkBlurry" : dark ? "photos.warnDark" : "photos.warnBlurry"
        return text.format(key, String(page))
    }
}

extension PhotoReadings {
    /// «готово 3 из 6».
    func progress(_ text: UIText) -> String {
        text.format("photos.progress", String(done), String(pages.count))
    }

    /// The summary after reading, one line a page: what was read and what is in doubt.
    func summary(_ text: UIText) -> [PageSummaryLine] {
        pages.indices.map { index in
            let page = index + 1
            switch pages[index] {
            case .failed(let message, _):
                return PageSummaryLine(page: page, text: text.format("photos.pageFailed", String(page), message), retake: true, unsure: true)
            case .read:
                guard let joined = joinedPages[page] else { return PageSummaryLine(page: page, text: text.format("photos.pageRead", String(page)), retake: false) }
                return PageSummaryLine.of(page, joined, text)
            case .waiting, .sending:
                return PageSummaryLine(page: page, text: text.format("photos.pageWaiting", String(page)), retake: false)
            }
        }
    }
}

/// One line of the summary: «Страница 4: 9 из 12 тактов под вопросом», and whether to offer «Переснять страницу».
struct PageSummaryLine: Equatable, Sendable, Identifiable {
    var page: Int
    var text: String
    var retake: Bool
    /// Some of the page's bars are in doubt, or the page was not read.
    var unsure = false
    var id: Int { page }

    static func of(_ page: Int, _ joined: JoinedPage, _ text: UIText) -> PageSummaryLine {
        let form = UIText.pluralForm(text.language, joined.bars)
        let number = String(page), bars = String(joined.bars), doubtful = String(joined.doubtful)
        switch joined.quality {
        case "poor":
            return PageSummaryLine(page: page, text: text.format("photos.pagePoor.\(form)", number, doubtful, bars), retake: true, unsure: true)
        case "weak":
            return PageSummaryLine(page: page, text: text.format("photos.pageWeak.\(form)", number, doubtful, bars), retake: true, unsure: true)
        default:
            let key = joined.doubtful > 0 ? "photos.pageDoubtful.\(form)" : "photos.pageClean.\(form)"
            return PageSummaryLine(page: page, text: text.format(key, number, doubtful, bars), retake: false, unsure: joined.doubtful > 0)
        }
    }
}
