import UIKit

#if DEBUG
/// `-ml-screens-pdf <pages>` (the UI tests' walk and speed tests, Debug builds only): a PDF of that many printed pages of
/// staves and notes, «Этюд из файла.pdf», is added to the library as a file picked for «PDF» is (`LibraryModel.open`),
/// which opens it on its screen. Drawn here, so the repository holds no one's sheet music. The picker of «Файлы» itself
/// is the system's and stays for the hand. `-ml-screens-pdf-scan <pages>` adds the same pages as pictures, a scan. `-ml-screens-pdf-file <path>` adds the PDF at that path so, one whose notes can
/// be read. `-ml-screens-pdf-notes <pages>`: the library, after `ScreensHook.start` has cleared it, gets «Пьеса с PDF», the
/// example piece's notes with such a PDF kept beside them (`SourcesController.addPages`), its pages shared evenly over the
/// bars.
enum PdfSeed {
    static let title = "Этюд из файла"
    static let notesTitle = "Пьеса с PDF"
    private static let sheet = CGRect(x: 0, y: 0, width: 595, height: 842)
    @MainActor private static var used = false

    /// Adds the PDF the launch asks for; once a launch.
    @MainActor
    static func add(to library: LibraryModel, arguments: [String] = ProcessInfo.processInfo.arguments) async {
        guard !used else { return }
        used = true
        if let path = value(of: "-ml-screens-pdf-file", arguments) { return await library.open(.success(URL(fileURLWithPath: path))) }
        let scan = asked("-ml-screens-pdf-scan", arguments)
        guard let count = scan ?? asked("-ml-screens-pdf", arguments) else { return }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("pdf-seed-\(UUID().uuidString)")
        let file = folder.appendingPathComponent("\(title).pdf")
        defer { try? FileManager.default.removeItem(at: folder) }
        let written = await Task.detached(priority: .userInitiated) { () -> Bool in
            guard (try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)) != nil else { return false }
            return (try? (scan == nil ? pages(count) : scanned(count)).write(to: file)) != nil
        }.value
        if written { await library.open(.success(file)) }
    }

    /// Makes the piece with notes and a PDF the launch asks for.
    @MainActor
    static func makeWithNotes(language: String, arguments: [String] = ProcessInfo.processInfo.arguments) async {
        guard let count = asked("-ml-screens-pdf-notes", arguments) else { return }
        _ = await saveWithNotes(pages: count, language: language)
    }

    /// Makes the piece the launch asks for (`-ml-screens-pdf-away`), of a PDF of so many pages that is not on this iPad.
    @MainActor
    static func makeAway(arguments: [String] = ProcessInfo.processInfo.arguments) async {
        guard let count = asked("-ml-screens-pdf-away", arguments) else { return }
        let sha256 = CloudSync.hash(Data(title.utf8))
        guard let file = await LibraryLink.create(fileName: "\(title).pdf", folder: "", sha256: sha256, bytes: 1, pages: count) else { return }
        try? Data(file.utf8).write(to: ProjectFiles.newURL(for: title, in: ProjectFiles.folder), options: .atomic)
    }

    /// The example piece with a PDF of `count` pages, in a new project file of the library; nil when it cannot be made.
    @MainActor
    static func saveWithNotes(pages count: Int, language: String) async -> URL? {
        guard let example = OpenPiece.example,
              case .success(let opened) = await OpenPiece.open(fileName: example.fileName, data: example.data, language: language, title: notesTitle)
        else { return nil }
        let sources = SourcesController()
        await sources.load(piece: opened.id, file: nil)
        await sources.addPages(pages(count), fileName: "\(notesTitle).pdf", kind: "pdf")
        _ = await MusicCore.run { PieceCore(piece: opened.id).send(.projectMetadata, facadeRequest(["title": notesTitle])) }
        return try? await ProjectFiles.saveNew(piece: opened.id, title: notesTitle).get()
    }

    /// How many pages the launch asks for by `name`.
    private static func asked(_ name: String, _ arguments: [String]) -> Int? {
        value(of: name, arguments).flatMap(Int.init).flatMap { $0 > 0 ? $0 : nil }
    }

    private static func value(of name: String, _ arguments: [String]) -> String? {
        guard let index = arguments.firstIndex(of: name), arguments.indices.contains(index + 1) else { return nil }
        return arguments[index + 1]
    }

    /// `count` pages, each with its number at the foot and ten staves of sixty-four notes, about as much to draw as a
    /// printed page of piano music has.
    private static func pages(_ count: Int) -> Data {
        UIGraphicsPDFRenderer(bounds: sheet).pdfData { context in
            for page in 1...count {
                context.beginPage()
                for staff in 0..<10 { draw(staff: staff, of: page, in: context.cgContext) }
                NSString(string: String(page)).draw(at: CGPoint(x: sheet.midX, y: 810), withAttributes: [.font: UIFont.systemFont(ofSize: 12)])
            }
        }
    }

    /// The same pages, each a picture with no line or letter of its own.
    private static func scanned(_ count: Int) -> Data {
        UIGraphicsPDFRenderer(bounds: sheet).pdfData { context in
            for page in 1...count {
                let picture = UIGraphicsImageRenderer(size: sheet.size).image { image in
                    UIColor.white.setFill()
                    image.fill(sheet)
                    for staff in 0..<10 { draw(staff: staff, of: page, in: image.cgContext) }
                }
                context.beginPage()
                picture.draw(in: sheet)
            }
        }
    }

    /// Five lines across the page and the notes on them, no two pages the same.
    private static func draw(staff: Int, of page: Int, in context: CGContext) {
        let top = CGFloat(50 + staff * 75)
        let lines = CGMutablePath(), heads = CGMutablePath(), stems = CGMutablePath()
        for line in 0..<5 {
            lines.move(to: CGPoint(x: 40, y: top + CGFloat(line * 6)))
            lines.addLine(to: CGPoint(x: 555, y: top + CGFloat(line * 6)))
        }
        for note in 0..<64 {
            let x = CGFloat(50 + note * 8), y = top + CGFloat((note * 7 + staff * 3 + page * 5) % 9 * 3)
            heads.addEllipse(in: CGRect(x: x, y: y - 2.5, width: 6, height: 5))
            stems.move(to: CGPoint(x: x + 6, y: y))
            stems.addLine(to: CGPoint(x: x + 6, y: y - 20))
        }
        context.setLineWidth(0.6)
        context.addPath(lines)
        context.addPath(stems)
        context.strokePath()
        context.addPath(heads)
        context.fillPath()
    }
}
#endif
