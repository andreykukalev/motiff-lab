import Foundation

/// What music-core's vector reader has read of one PDF so far, page by page (`document.vector`): the pages with their notes,
/// those it left and why, and those with no music.
struct PdfPagesRead: Sendable {
    /// The reader's name, "vector 6".
    private(set) var engine = ""
    /// How many pages the PDF has; 0 until one was asked for.
    private(set) var count = 0
    private(set) var pages: [VectorPage] = []
    /// What the pages say together, once each was read.
    private(set) var check: PdfCheck?

    /// Takes the answer to a page asked for; false when it is none.
    mutating func take(_ answer: String) -> Bool {
        guard let object = facadeObject(answer), object["error"] == nil, let engine = object["engine"] as? String,
              let count = object["pages"] as? Int, let page = VectorPage(object) else { return false }
        (self.engine, self.count) = (engine, count)
        pages.append(page)
        check = PdfCheck(object)
        return true
    }

    /// The page to ask for next, from 1; nil once each was.
    var next: Int? { pages.isEmpty || pages.count < count ? pages.count + 1 : nil }

    /// The pages whose notes were read, those the reader left, and those with no music, from 1.
    var read: [Int] { pages.filter { $0.musicXml != nil }.map(\.number) }
    var unread: [Int] { pages.filter { $0.musicXml == nil && $0.kind != "blank" }.map(\.number) }
    var blank: [Int] { pages.filter { $0.kind == "blank" }.map(\.number) }

    /// `document.read` for the pages read, joined into `score`.
    func request(score: String, language: String, now: Date) -> [String: Any] {
        let reports = pages.filter { $0.musicXml != nil }.compactMap(\.report)
        return DocumentRead.request(musicXml: Data(score.utf8), engine: engine, pages: count, reports: reports.count == read.count ? reports : nil,
                                    language: language, now: now, unread: unread, read: read, blank: blank)
    }
}

/// Reads the notes of a PDF piece on the iPad, one page at a time, so there is something to say of how far it is and a way
/// to stop. It reads a copy of the PDF opened in music-core as a piece of its own, so it goes on when the piece is left.
@MainActor
final class PdfReader {
    private(set) var pages = PdfPagesRead()
    /// Whether the pages come with their music; without it only what can be read is found (`PdfChecks`).
    private let withMusic: Bool
    private var copy: Int32?

    init(withMusic: Bool = true) {
        self.withMusic = withMusic
    }

    /// The PDF of the open `piece`; nil when it has none here.
    static func document(of piece: Int32, beside: Bool = false) async -> Data? {
        await MusicCore.run { facadeObject(PieceCore(piece: piece).send(beside ? .sourcesPdf : .document)).flatMap { $0["pdf"] as? String }.flatMap { Data(base64Encoded: $0) } }
    }

    /// The PDF itself of what `AwayPdf.document` gives: as it is, or out of the project file that keeps it, opened for it; nil when there is none.
    static func document(in found: (name: String, data: Data)) async -> Data? {
        if found.data.starts(with: Data("%PDF".utf8)) { return found.data }
        guard case .success(let piece) = await OpenPiece.open(fileName: found.name, data: found.data, language: AppLanguage.current) else { return nil }
        let pdf = await document(of: piece.id)
        _ = await MusicCore.run { MusicCore.close(piece: piece.id) }
        return pdf
    }

    /// Opens the copy of the PDF of the open `piece`; false when there is none to read. `beside`: the PDF kept in a piece open
    /// as its notes.
    func open(_ piece: Int32, beside: Bool = false) async -> Bool {
        guard let document = await Self.document(of: piece, beside: beside) else { return false }
        return await open(fileName: "score.pdf", data: document)
    }

    /// Opens the copy from a PDF, or from the project file of a piece that is only a PDF kept in it; false when it does not open.
    func open(fileName: String, data: Data) async -> Bool {
        guard case .success(let opened) = await OpenPiece.open(fileName: fileName, data: data, language: AppLanguage.current) else { return false }
        copy = opened.id
        return true
    }

    /// Reads the next page; false when music-core does not answer it, or there is none.
    func readNext() async -> Bool {
        guard let copy, let page = pages.next else { return false }
        let request = facadeRequest(withMusic ? ["page": page] : ["page": page, "music": false])
        return pages.take(await MusicCore.run { PieceCore(piece: copy).send(.documentVector, request) })
    }

    /// The pages read, joined, as the notes to put into the piece (`DocumentRead`); nil when they do not join.
    func notes() async -> [String: Any]? {
        guard let score = await ScanServer.join(pages.pages.compactMap(\.musicXml)) else { return nil }
        return pages.request(score: score, language: AppLanguage.current, now: Date())
    }

    /// The copy closed in music-core. The reader has read its last.
    func close() {
        guard let copy else { return }
        self.copy = nil
        Task { _ = await MusicCore.run { MusicCore.close(piece: copy) } }
    }
}
