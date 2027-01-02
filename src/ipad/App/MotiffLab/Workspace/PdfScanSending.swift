import Foundation

/// The scanned pages of one PDF with the scan server (brief 4.12.3; canvas B-77, B-78): sent once the musician said so, followed until
/// they are read, and gone from the server as soon as the notes are here or are wanted no more. With the connection or the server lost on the
/// way it gives up after a while, and the server goes on reading: `lost` is the job to go on with (E-pdf-67). The pages the iPad reads itself stay on it.
/// The PdfNotesReading that made it owns it and puts the notes into the piece.
@MainActor
final class PdfScanSending {
    private let target: ScanTarget
    private var job: ScanJobRecord?
    private var wanted = true
    /// The job was asked no more, for it did not answer.
    private var gaveUp = false
    private let pause: (Double) async -> Void
    /// The job given up on while the server still had it.
    private(set) var lost: Job?

    /// A job on a server.
    struct Job {
        let record: ScanJobRecord
        let address: URL
    }

    /// `lost`: the job of a sending before it, gone on with where its server is the same.
    init(to target: ScanTarget, lost: Job? = nil, pause: @escaping (Double) async -> Void = { try? await Task.sleep(nanoseconds: UInt64($0 * 1_000_000_000)) }) {
        (self.target, self.pause) = (target, pause)
        job = lost.flatMap { $0.address == target.address ? $0.record : nil }
    }

    /// Sends `pdf` and gives `document.read`'s request for what came of it, or why nothing did; `hear` hears how far its pages are.
    func read(_ pdf: (name: String, data: Data), hear: (ScanJobStatus) -> Void) async -> Result<[String: Any], ScanProblem> {
        guard let document = OpenPiece.readablePdf(pdf.data) else { return .failure(.unreadablePdf) }
        let pages = document.pageCount
        guard pages <= ScanParts.mostPages else { return .failure(.tooManyPages(pages)) }
        let resumed = job != nil
        var read = await answer(pdf, pages: pages, hear: hear)
        // The server has the job no more: the pages go again, as the musician asked.
        if resumed, wanted, !gaveUp, case .failure(let why)? = read, why.isJobGone {
            job = nil
            read = await answer(pdf, pages: pages, hear: hear)
        }
        guard wanted else {
            // The server took it while it was being given up.
            forget()
            return .failure(.stopped)
        }
        if case .failure(let why)? = read, let job, gaveUp || why == .offline || why == .unreachable(target.address) {
            lost = Job(record: job, address: target.address)
            self.job = nil
        }
        guard let read else { return .failure(.notAScanServer) }
        return read.map { DocumentRead.request($0.result, pages: pages, language: AppLanguage.current, now: Date()) }
    }

    private func answer(_ pdf: (name: String, data: Data), pages: Int, hear: (ScanJobStatus) -> Void) async -> Result<(result: ScanResult, job: ScanJobRecord?), ScanProblem>? {
        // Of a job gone on with, until the server says more.
        var last = job.map { ScanJobStatus.beforeSending(pages: $0.pages, waking: false) }
        return await ScanServer.readByJob(fileName: pdf.name, data: pdf.data, pages: pages, to: target, job: job, keep: { job = $0 }, hear: { status in
            if status.state != "waking" { last = status }
            if wanted { hear(status) }
        }, wanted: { wanted }, missed: { why, asks in
            if wanted, let last { hear(last.unheard(offline: why == .offline)) }
            gaveUp = asks >= ScanJobs.mostAsks
            return !gaveUp
        }, pause: pause)
    }

    /// Nothing more is waited for, and the server deletes what it has of it.
    func forget() {
        wanted = false
        guard let job else { return }
        self.job = nil
        Task { [target] in await ScanServer.deleteJob(job.id, to: target) }
    }
}

private extension ScanProblem {
    /// A refusal of a job's state: the server does not know it any more.
    var isJobGone: Bool {
        switch self {
        case .server, .notAScanServer, .unreadableAnswer: true
        default: false
        }
    }
}

extension PdfCheck {
    /// The pages that go to the scan server, where some are pictures of pages: those and what else the iPad does not read. A PDF with none,
    /// or of words alone, says why it cannot be read (canvas PD-22).
    var forServer: [Int] { (kind == .part || kind == .scan) && unread.contains { $0.reason == "image" } ? unread.map(\.page) : [] }
}
