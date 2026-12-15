import Combine
import Foundation
import PDFKit

/// Reading the notes from a PDF of photographed pages (v0.4, «Фото страниц»): one page a request to the scan server the
/// player set, so each page shows when it is done and can be sent again; the pages read are joined by music-core
/// (`scan.join`, `replace` for a page read again), and the server's page reports count in its doubtful bars. The notes stay
/// detected; the reports the join took are kept with them (`document.read`, v0.4), so Check tells each page's quality.
@MainActor
final class PhotoReader: ObservableObject {
    @Published private(set) var readings = PhotoReadings(count: 0)
    @Published private(set) var warnings: [PageWarning] = []
    @Published private(set) var measuring = false
    @Published private(set) var engine = "unknown engine"
    @Published var problem: String?
    private var measuredPages = -1

    /// The warnings on photos too dark or too soft, measured once for these pages, before anything is sent.
    func prepare(_ document: PDFDocument) async {
        if readings.pages.count != document.pageCount { readings = PhotoReadings(count: document.pageCount) }
        guard measuredPages != document.pageCount, !measuring else { return }
        measuring = true
        defer { measuring = false }
        var found: [PageWarning] = []
        for index in 0..<document.pageCount {
            guard let page = document.page(at: index), let photo = PhotoImages.photo(of: page) else { continue }
            if let warning = PageWarning(page: index + 1, look: await PhotoImages.look(photo)) { found.append(warning) }
        }
        warnings = found
        measuredPages = document.pageCount
    }

    /// Sends each page not read yet, one after another, then joins what was read. Answers why nothing could be read, or nil.
    func readAll(_ document: PDFDocument, address: URL, account: Account, text: UIText) async -> String? {
        problem = nil
        for page in 1...max(1, document.pageCount) where !readings.pages.indices.contains(page - 1) || !readings.pages[page - 1].isDone {
            if let stop = await send(page, document, address: address, account: account, text: text) { return stop }
        }
        await join(again: nil)
        return readings.done == 0 ? text["photos.noneRead"] : nil
    }

    /// One page sent again, and joined in place of its earlier reading.
    func read(_ page: Int, _ document: PDFDocument, address: URL, account: Account, text: UIText) async {
        problem = nil
        if let stop = await send(page, document, address: address, account: account, text: text) {
            problem = stop
            return
        }
        await join(again: page)
    }

    /// The page photographed again, put in the PDF in place of the old photo (`document.replace`), to be read again.
    func retake(_ page: Int, _ document: PDFDocument, photo: Data, piece: Int32) async -> Bool {
        guard let pdf = PhotoImages.pdf(document, replacing: page - 1, with: photo) else { return false }
        let request = facadeRequest(["pdf": pdf.base64EncodedString()])
        let answer = await MusicCore.run { PieceCore(piece: piece).send(.documentReplace, request) }
        guard let object = facadeObject(answer), object["error"] == nil else {
            problem = facadeObject(answer)?["message"] as? String
            return false
        }
        readings.set(page, .waiting)
        if let index = warnings.firstIndex(where: { $0.page == page }) { warnings.remove(at: index) }
        if let look = await PhotoImages.look(photo), let warning = PageWarning(page: page, look: look) { warnings.append(warning) }
        return true
    }

    /// Sends one page; answers why to stop sending the others (no server, sign-in, Pro), else nil.
    private func send(_ page: Int, _ document: PDFDocument, address: URL, account: Account, text: UIText) async -> String? {
        guard let pdfPage = document.page(at: page - 1), let photo = PhotoImages.photo(of: pdfPage) else {
            readings.set(page, .failed(message: text["photos.pageUnreadable"], report: nil))
            return nil
        }
        readings.set(page, .sending)
        let answer = await ScanServer.recognisePage(fileName: "page-\(page).jpg", data: photo, address: address, account: account)
        switch answer.result {
        case .success(let read):
            engine = read.engine
            readings.set(page, .read(musicXml: String(decoding: read.musicXml, as: UTF8.self), report: answer.report))
            return nil
        case .failure(let failure):
            readings.set(page, .failed(message: failure.text(text), report: answer.report))
            if failure.failsOnlyItsPage { return nil }
            return failure.text(text)
        }
    }

    private func join(again: Int?) async {
        let read = readings.readPages
        guard let request = readings.joinRequest(again: again) else { return }
        let json = facadeRequest(request)
        let answer = await MusicCore.run { PieceCore.sendWithoutPiece(.scanJoin, json) }
        guard let object = facadeObject(answer), readings.joined(object, from: read, reports: request["reports"] as? [String]) else {
            problem = FacadeAnswer.message(answer) ?? UIText.current["parts.pdf.failedNoWord"]
            return
        }
    }
}
