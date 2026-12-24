import UIKit

#if DEBUG
/// `-ml-screens-pdf <pages>` (the UI tests' walk and speed tests, Debug builds only): a PDF of that many printed pages of
/// staves and notes, «Этюд из файла.pdf», is added to the library as a file picked for «PDF» is (`LibraryModel.open`),
/// which opens it on its screen. Drawn here, so the repository holds no one's sheet music. The picker of «Файлы» itself
/// is the system's and stays for the hand.
enum PdfSeed {
    static let title = "Этюд из файла"
    private static let sheet = CGRect(x: 0, y: 0, width: 595, height: 842)
    @MainActor private static var used = false

    /// Adds the PDF the launch asks for; once a launch.
    @MainActor
    static func add(to library: LibraryModel, arguments: [String] = ProcessInfo.processInfo.arguments) async {
        guard !used, let index = arguments.firstIndex(of: "-ml-screens-pdf"), arguments.indices.contains(index + 1),
              let count = Int(arguments[index + 1]), count > 0 else { return }
        used = true
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("pdf-seed-\(UUID().uuidString)")
        let file = folder.appendingPathComponent("\(title).pdf")
        defer { try? FileManager.default.removeItem(at: folder) }
        let written = await Task.detached(priority: .userInitiated) { () -> Bool in
            guard (try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)) != nil else { return false }
            return (try? pages(count).write(to: file)) != nil
        }.value
        if written { await library.open(.success(file)) }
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
