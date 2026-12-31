import PDFKit
import SwiftUI

/// A page the player bookmarked in a PDF piece, as music-core answers `document.marks` (0023).
struct PageBookmarkEntry: Identifiable, Equatable, Sendable {
    var id: String
    var page: Int
    var name: String?
}

/// The PDF piece open on the screen (0023, the web app's PdfReader): the pages as the player added them, read by PDFKit,
/// the page under the bar, kept on the device to reopen at, and the bookmarked pages, kept with the project through
/// music-core's `document` calls. Nothing on the pages is music the app knows, so nothing here plays or selects. It holds the
/// strokes on the pages, each kept against its page, in the page's own spaces, and draws them; what writes them is PdfPen's.
@MainActor
final class PdfController: NSObject, ObservableObject {
    @Published private(set) var document: PDFDocument?
    /// The page under the bar, from 1, and the last page in view with two to a row.
    @Published private(set) var page = 0
    @Published private(set) var lastPage = 0
    @Published private(set) var pageCount = 0
    /// Whether a turn forward has nowhere to go from where the pages rest.
    @Published private(set) var atEnd = false
    @Published private(set) var bookmarks: [PageBookmarkEntry] = []
    @Published var problem: String?
    /// The PDF is the player's photos of pages (v0.4, «Фото страниц»), read page by page.
    @Published private(set) var isPhotos = false
    /// The PDF's file name as the player added it.
    private(set) var fileName = "score.pdf"
    /// The pieces split from this one and where it was split from (v0.4, «Пьесы в файле»): the library's, then this
    /// screen's own split.
    @Published var family = PieceFamily()

    /// The strokes on the pages, as music-core answered the last call.
    @Published private(set) var strokes: [DocumentStroke] = []
    /// The strokes as the pages show them, of those kept: with what the eraser did and has not saved yet (PdfPen).
    var shown: ([DocumentStroke]) -> [DocumentStroke] = { $0 }

    /// The page to open at once the pages are laid out, or where on them: the place the player left them at (#511 section
    /// 10), or a line at its height (#1352); 0 while the PDF is not read and no page was asked for (`open(at:)`).
    private(set) var startPage = 0
    private(set) var start: PdfStart?
    weak var view: PDFView?
    /// The pages turned or brought to a page are at rest in the view (`BarPdfView.rested`), for the speed tests' mark.
    var rested: () -> Void = {}
    /// The pen over the pages, and who writes and who scrolls (#479 items 7 and 18).
    let ink = InkInput()
    /// The pages' view was made, a new one each time they come on the screen, and the pen is over it.
    var attached: (BarPdfView) -> Void = { _ in }
    /// The swipes that turn the pages and the two fingers' double tap (PdfPaging.swift).
    let pageTurns = PageTurnGestures()
    /// The pages, from 1, that carry a stroke or a bookmark's tab now: only these and those marked anew are drawn again
    /// (`markPages`), so a PDF of a hundred pages is not gone through for one mark.
    private var markedPages: Set<Int> = []
    private(set) var piece: Int32 = 0
    private(set) var projectId: String?

    override init() {
        super.init()
        ProbeCounts.shared.add("pdf")
    }

    deinit {
        ProbeCounts.shared.add("pdf", -1)
    }

    /// The bookmark on the page under the bar, if any.
    var currentBookmark: PageBookmarkEntry? { bookmarks.first { $0.page == page } }

    /// The page the player was last on in this PDF, kept on the device as the web app keeps it (`pdf.page.<id>`).
    static func pageKey(_ id: String) -> String { ViewStates.pdfPageKey(id) }

    /// A PDF piece as music-core answers it, its bytes decoded.
    private struct Answer: Sendable {
        let data: Data
        let fileName: String
        let isPhotos: Bool
        let bookmarks: [PageBookmarkEntry]
        let strokes: [DocumentStroke]
        let projectId: String?
    }

    /// Asks music-core for the PDF and its marks; off the main thread, as a PDF of a hundred pages takes a while to decode.
    /// `beside`: the PDF kept in a piece open as its notes.
    nonisolated private static func answer(_ piece: Int32, beside: Bool) -> Answer? {
        guard let object = facadeObject(PieceCore(piece: piece).send(beside ? .sourcesPdf : .document)), object["error"] == nil,
              let data = (object["pdf"] as? String).flatMap({ Data(base64Encoded: $0) }) else { return nil }
        let name = object["fileName"] as? String ?? ""
        return Answer(data: data, fileName: name.isEmpty ? "score.pdf" : name, isPhotos: object["kind"] as? String == "images",
                      bookmarks: bookmarks(object["marks"]), strokes: DocumentStroke.list(object["marks"]),
                      projectId: (facadeObject(PieceCore(piece: piece).send(.project))?["project"] as? [String: Any])?["id"] as? String)
    }

    /// Loads the pages and marks of a PDF piece, or of the PDF `beside` a piece's notes; it opens at the page asked for from
    /// the notes (`open(at:)`), else where the player left it.
    func load(piece: Int32, beside: Bool = false, text: UIText) async {
        self.piece = piece
        #if DEBUG
        ScreensProbe.pdf = self
        if !beside { ScreensProbe.latest = "pdf" }
        #endif
        let answer = await MusicCore.run { Self.answer(piece, beside: beside) }
        ProbeCounts.shared.mark("document")
        guard let answer, let read = PDFDocument(data: answer.data), read.pageCount > 0 else {
            problem = text["pdf.unreadable"]
            return
        }
        projectId = answer.projectId
        pageCount = read.pageCount
        if document == nil, startPage > 0 {
            open(at: startPage)
        } else if let projectId {
            let kept = UserDefaults.standard.integer(forKey: Self.pageKey(projectId))
            startPage = kept > 0 ? min(kept, read.pageCount) : 1
            start = ViewStates.pdf(projectId, shownPage: kept).flatMap { $0.page <= read.pageCount ? .left($0) : nil }
        } else {
            startPage = 1
        }
        bookmarks = answer.bookmarks
        strokes = answer.strokes
        isPhotos = answer.isPhotos
        fileName = answer.fileName
        document = read
        ProbeCounts.shared.mark("pdfshown")
        markPages()
    }

    /// The next view of the pages opens at `page` (from the notes of the same piece), not where the pages were left; past the
    /// last, at the last. A PDF not read yet opens there once it is (`load`).
    func open(at page: Int) {
        startPage = max(1, pageCount > 0 ? min(page, pageCount) : page)
        start = nil
        // The pages in view until the view tells its own: never those of the view before.
        if document != nil { (self.page, lastPage) = (startPage, startPage) }
    }

    /// The next view of the pages opens where `start` says, once they are read.
    func open(at start: PdfStart) {
        open(at: start.page)
        self.start = start
    }

    /// The pages in view changed: the page under the bar, kept on the device.
    func shown(first: Int, last: Int) {
        guard first > 0, first != page || last != lastPage else { return }
        page = first
        lastPage = max(first, last)
        if let projectId { Self.keep(page: first, of: projectId) }
    }

    /// The pages came to rest, at the piece's end or not.
    func ends(_ end: Bool) {
        if atEnd != end { atEnd = end }
    }

    /// Keeps on the device the page the PDF of the piece `id` opens at.
    static func keep(page: Int, of id: String) { UserDefaults.standard.set(page, forKey: pageKey(id)) }

    /// Brings a page to the top of the view, just under the bar (#495 UX-12), as the notes bring theirs.
    func go(to page: Int) {
        guard let view, let document, let target = document.page(at: max(0, min(page, document.pageCount) - 1)) else { return }
        if let pages = view as? BarPdfView {
            pages.rest(on: target)
        } else {
            view.go(to: target)
        }
    }

    /// The bookmark in the bar: marks the page under it, or takes its bookmark away.
    func toggleBookmark() async {
        guard page > 0 else { return }
        if let bookmark = currentBookmark {
            await change(.documentBookmarkRemove, ["id": bookmark.id])
        } else {
            await change(.documentBookmarkAdd, ["page": page, "now": ISO8601DateFormatter().string(from: Date())])
        }
    }

    func rename(_ bookmark: PageBookmarkEntry, _ name: String) async {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed != (bookmark.name ?? "") else { return }
        await change(.documentBookmarkRename, ["id": bookmark.id, "name": trimmed])
    }

    func remove(_ bookmark: PageBookmarkEntry) async {
        await change(.documentBookmarkRemove, ["id": bookmark.id])
    }

    /// A change through music-core; the pages are drawn from its answer unless `draws` is false, for the first of two calls
    /// that make one change, so they never show it half done. Whether music-core took it.
    @discardableResult
    func change(_ call: PieceCore.Call, _ fields: [String: Any], draws: Bool = true) async -> Bool {
        let request = facadeRequest(fields)
        let piece = piece
        let answer = await MusicCore.run { PieceCore(piece: piece).send(call, request) }
        guard let object = facadeObject(answer) else { return false }
        if object["error"] != nil {
            problem = object["message"] as? String
            return false
        }
        guard draws else { return true }
        bookmarks = Self.bookmarks(object["marks"])
        strokes = DocumentStroke.list(object["marks"])
        markPages()
        return true
    }

    /// The strokes on each page and the carmine tab on each bookmarked page's right edge, near the top (the web app's
    /// `.pdf-page.bookmarked`), drawn by PDFKit with the pages; the strokes as the eraser left them while it is pressed.
    func markPages() {
        guard let document else { return }
        let marked = Set(bookmarks.map(\.page))
        let inked = Dictionary(grouping: shown(strokes), by: \.page)
        let now = marked.union(inked.keys)
        defer { markedPages = now }
        for number in markedPages.union(now) where (1...document.pageCount).contains(number) {
            guard let page = document.page(at: number - 1) else { continue }
            if InkProbe.differs {
                differ(page, inked[number] ?? [])
                continue
            }
            for annotation in page.annotations where annotation is BookmarkTab || annotation is InkMark {
                page.removeAnnotation(annotation)
            }
            for mark in InkMark.marks(inked[number] ?? [], on: page) {
                page.addAnnotation(mark)
            }
            if marked.contains(number) {
                page.addAnnotation(BookmarkTab(on: page))
            }
        }
        view?.setNeedsDisplay()
        view?.documentView?.setNeedsDisplay()
    }

    /// One page's strokes drawn again, `number` from 1, as the eraser moves over it.
    func markInk(on number: Int) {
        guard let page = document?.page(at: number - 1) else { return }
        if InkProbe.differs {
            differ(page, shown(strokes).filter { $0.page == number })
            view?.annotationsChanged(on: page)
            return
        }
        for annotation in page.annotations where annotation is InkMark {
            page.removeAnnotation(annotation)
        }
        for mark in InkMark.marks(shown(strokes).filter { $0.page == number }, on: page) {
            page.addAnnotation(mark)
        }
        view?.annotationsChanged(on: page)
    }

    private func differ(_ page: PDFPage, _ strokes: [DocumentStroke]) {
        let change = InkMark.change(page.annotations.compactMap { $0 as? InkMark }, to: strokes, on: page)
        change.gone.forEach(page.removeAnnotation)
        change.new.forEach(page.addAnnotation)
    }

    nonisolated static func bookmarks(_ marks: Any?) -> [PageBookmarkEntry] {
        let list = (marks as? [String: Any])?["bookmarks"] as? [[String: Any]] ?? []
        return list.compactMap { entry in
            guard let id = entry["id"] as? String, let page = (entry["page"] as? NSNumber)?.intValue else { return nil }
            return PageBookmarkEntry(id: id, page: page, name: entry["name"] as? String)
        }
    }
}

extension PdfController {
    /// The pen over a view of the pages just made (InkInput).
    func attach(to view: BarPdfView) {
        ink.attach(to: view, pan: view.scroll?.panGestureRecognizer)
        attached(view)
    }

    /// Keeps where the pages are on the device (#511 section 10), with the page under the bar; nothing before they are laid out.
    func keepView() {
        guard let projectId, let pages = view as? BarPdfView, let state = pages.viewState() else { return }
        ViewStates.keep(state, projectId)
    }
}
