import Foundation

/// The scanned pages of one PDF with the scan server (brief 4.12.3; canvas B-77, B-78): sent once the musician said so, followed until
/// they are read, and gone from the server as soon as the notes are here or are wanted no more. The pages the iPad reads itself stay on it.
/// The PdfNotesReading that made it owns it and puts the notes into the piece.
@MainActor
final class PdfScanSending {
    private let target: ScanTarget
    private var job: ScanJobRecord?
    private var wanted = true

    init(to target: ScanTarget) {
        self.target = target
    }

    /// Sends `pdf` and gives `document.read`'s request for what came of it, or why nothing did; `hear` hears how far its pages are.
    func read(_ pdf: (name: String, data: Data), hear: (ScanJobStatus) -> Void) async -> Result<[String: Any], ScanProblem> {
        guard let document = OpenPiece.readablePdf(pdf.data) else { return .failure(.unreadablePdf) }
        let pages = document.pageCount
        guard pages <= ScanParts.mostPages else { return .failure(.tooManyPages(pages)) }
        let read = await ScanServer.readByJob(fileName: pdf.name, data: pdf.data, pages: pages, to: target, keep: { job = $0 },
                                              hear: { if wanted { hear($0) } }, wanted: { wanted })
        guard wanted else {
            // The server took it while it was being given up.
            forget()
            return .failure(.stopped)
        }
        guard let read else { return .failure(.notAScanServer) }
        return read.map { DocumentRead.request($0.result, pages: pages, language: AppLanguage.current, now: Date()) }
    }

    /// Nothing more is waited for, and the server deletes what it has of it.
    func forget() {
        wanted = false
        guard let job else { return }
        self.job = nil
        Task { [target] in await ScanServer.deleteJob(job.id, to: target) }
    }
}

extension PdfCheck {
    /// The pages that go to the scan server, where some are pictures of pages: those and what else the iPad does not read. A PDF with none,
    /// or of words alone, says why it cannot be read (canvas PD-22).
    var forServer: [Int] { (kind == .part || kind == .scan) && unread.contains { $0.reason == "image" } ? unread.map(\.page) : [] }
}
