import Foundation
import PDFKit

/// A score sent a page a request (v0.5, issue #479; v0.5.6, #533 section 1): the PDF is cut into
/// one-page PDFs, each that page as it is, sent one after another to the same server, so each answer is a real step of
/// the progress (`ScanProgress`); music-core joins what they read (`scan.join`), as the server joins its pages, so each
/// page of the PDF still starts in the notes where it did. Nothing changes on the server, and any server, an older one
/// on the player's own computer too, reads a one-page PDF.
enum ScanParts {
    /// The most pages a score may have to be recognised (Andrei, 2026-11-13).
    static let mostPages = 100
    /// The pages a server is taken to read in one request when a plan is asked for without saying.
    static let safePages = 4
    /// The pages the iPad sends a request.
    static let pagesARequest = 1

    /// The parts, pages from 1: consecutive, in order, each as full as it can be. One part when the PDF fits.
    static func plan(pages: Int, maxPages: Int) -> [ClosedRange<Int>] {
        let size = maxPages < 1 ? safePages : maxPages
        let count = max(1, pages)
        return stride(from: 1, through: count, by: size).map { $0...min(count, $0 + size - 1) }
    }

    /// The pages of the document as a PDF of their own; nil when one cannot be copied.
    static func part(of document: PDFDocument, _ pages: ClosedRange<Int>) -> Data? {
        let part = PDFDocument()
        for number in pages {
            guard let page = document.page(at: number - 1)?.copy() as? PDFPage else { return nil }
            part.insert(page, at: part.pageCount)
        }
        return part.dataRepresentation()
    }
}

/// Hears how far a score's notes are read, on the main actor.
typealias ScanProgressListener = @MainActor @Sendable (ScanProgress) -> Void

/// How far the notes of one score are read (v0.5.6, #533 section 1): the pages whose notes
/// are back are done, the page sent is current, the rest wait; nothing moves by time alone. The time left is told only
/// from the pages already read, timed from send to answer: their mean times the pages not back yet, none before the first.
struct ScanProgress: Equatable, Sendable {
    /// Where one page is.
    enum State: Equatable, Sendable {
        case done, current, waiting
    }

    let pages: Int
    /// The pages whose notes are back.
    private(set) var done = 0
    /// How long each page read took, from send to answer, in milliseconds.
    private(set) var milliseconds: [Int] = []
    /// The seconds left as a scan job's server tells them (decision record 0035), in place of the pages timed here.
    private(set) var secondsLeft: Int?
    /// The scan job's server has not answered yet: it is waking up (`ScanJobStatus.waking`).
    private(set) var waking = false

    /// Who hears the progress of a score read in this task: Recognise notes' panel sets it around its send.
    @TaskLocal static var listener: ScanProgressListener? = nil

    init(pages: Int) {
        self.pages = max(1, pages)
    }

    /// A scan job's pages as its server tells them: those every engine has finished with, and about how long is left.
    init(pages: Int, done: Int, secondsLeft: Int?) {
        self.pages = max(1, pages)
        self.done = min(self.pages, max(0, done))
        self.secondsLeft = secondsLeft.map { max(0, $0) }
    }

    /// The minutes left as the server tells them, at least one.
    var told: Int? { secondsLeft.map { max(1, ($0 + 59) / 60) } }

    /// `pages` about to go to a scan job's server that is waking up.
    static func waking(pages: Int) -> ScanProgress {
        var progress = ScanProgress(pages: pages)
        progress.waking = true
        return progress
    }

    /// The page being read, from 1; nil once every page is back.
    var current: Int? { done < pages ? done + 1 : nil }

    func state(_ page: Int) -> State {
        page <= done ? .done : page == done + 1 ? .current : .waiting
    }

    /// Each page's state, page 1 first.
    var states: [State] { (1...pages).map(state) }

    /// The current page's notes came back after `milliseconds`: the next page is current.
    func read(after milliseconds: Int) -> ScanProgress {
        guard done < pages else { return self }
        var next = self
        next.done += 1
        next.milliseconds.append(max(0, milliseconds))
        return next
    }

    /// About how many minutes are left, at least one; nil before the first page is back, or once all are.
    var minutesLeft: Int? { told ?? Self.minutes(measured: milliseconds, pagesLeft: pages - done) }

    /// About how many minutes `pagesLeft` pages take from the pages `measured`: their mean, rounded up, at least one.
    static func minutes(measured: [Int], pagesLeft: Int) -> Int? {
        guard !measured.isEmpty, pagesLeft > 0 else { return nil }
        let left = measured.reduce(0, +) * pagesLeft / measured.count
        return max(1, (left + 59_999) / 60_000)
    }

    /// The milliseconds since `start`, as a page is timed.
    static func since(_ start: Date) -> Int { Int((Date().timeIntervalSince(start) * 1000).rounded()) }
}

extension ScanServer {
    /// The PDF's pages sent one a request and their notes joined by music-core, or the first page's problem; `report`
    /// hears as each page is sent and as its notes come back.
    static func recognisePages(fileName: String, document: PDFDocument, address: URL, account: Account, report: ScanProgressListener?) async -> Result<ScanResult, ScanProblem> {
        let name = (fileName as NSString).deletingPathExtension
        var progress = ScanProgress(pages: document.pageCount)
        var read: [String] = []
        var reports: [String] = []
        var engine = ""
        let plan = ScanParts.plan(pages: document.pageCount, maxPages: ScanParts.pagesARequest)
        for pages in plan {
            report?(progress)
            guard let part = ScanParts.part(of: document, pages) else { return .failure(.unreadablePdf) }
            let start = Date()
            let sent = await recognisePage(fileName: "\(name) \(pages.lowerBound).pdf", data: part, address: address, account: account)
            switch sent.result {
            case .failure(let problem):
                return .failure(problem.on(page: pages.lowerBound))
            case .success(let scanned):
                progress = progress.read(after: ScanProgress.since(start))
                read.append(String(decoding: scanned.musicXml, as: UTF8.self))
                engine = scanned.engine
                if let header = scanned.report { reports.append(header) }
            }
        }
        report?(progress)
        let json = facadeRequest(["pages": read])
        let answer = await MusicCore.run { PieceCore.sendWithoutPiece(.scanJoin, json) }
        guard let object = facadeObject(answer), object["error"] == nil, let score = object["score"] as? String else {
            return .failure(.notJoined)
        }
        let all = reports.count == plan.count ? reports : nil
        return .success(ScanResult(musicXml: Data(score.utf8), engine: engine, pages: document.pageCount, report: nil, partReports: all))
    }
}
