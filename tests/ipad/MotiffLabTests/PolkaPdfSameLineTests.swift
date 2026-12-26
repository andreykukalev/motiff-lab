import XCTest
@testable import MotiffLab

/// «PDF | Ноты» keeps the line in view at its height, both ways (#1352): the PDF is a real one in a window, the notes stand
/// where the test says.
@MainActor
final class PolkaPdfSameLineTests: XCTestCase {
    /// The notes, which only keep where they were brought.
    private final class StandingNotes: LineStands {
        var showsTwo = false
        var now: ScoreLineStand?
        private(set) var brought: [ScoreLineStand] = []

        func inView(holding tick: Double?) async -> ScoreLineStand? { now }
        func atRest(holding tick: Double?) async -> ScoreLineStand? { now }

        func stand(on line: ScoreLineStand) async -> Bool {
            brought.append(line)
            now = line
            return true
        }
    }

    private let notes = StandingNotes()

    /// The example's notes with a PDF of five pages, two staves to a line, five lines to a page, whose bars music-core knows.
    private func opened(on source: PolkaPieceMaterials.Source = .notes) async throws -> (session: PolkaPieceSession, materials: PolkaPieceMaterials, pdf: PdfController, line: PolkaPdfSameLine) {
        let saved = await PdfSeed.saveWithNotes(pages: 5, language: "en")
        let file = try XCTUnwrap(saved)
        addTeardownBlock { try? FileManager.default.removeItem(at: file) }
        let piece = try await OpenPiece.open(fileName: file.lastPathComponent, data: Data(contentsOf: file), language: "en").get()
        let session = PolkaPieceSession(piece: piece), materials = PolkaPieceMaterials(piece: piece, on: source)
        var line: PolkaPdfSameLine?
        let beside = PolkaPdfBeside { [notes] _, pdf, pages in
            let made = PolkaPdfSameLine(notes, pdf, pages: pages) { Self.lines(of: pages.starts) }
            line = made
            return made
        }
        addTeardownBlock { @MainActor in
            session.player.shutdown()
            _ = beside
            _ = MusicCore.close(piece: piece.id)
        }
        beside.wire(session, materials)
        // As its screen reads it, which the piece begins with.
        if source == .pdf { await beside.session?.appeared() }
        return try (session, materials, XCTUnwrap(beside.session?.pdf), XCTUnwrap(line))
    }

    /// Five lines to each page, shared evenly over its time.
    private static func lines(of pages: [Double]) -> [Double] {
        zip(pages, pages.dropFirst() + [(pages.last ?? 0) + 4800]).flatMap { start, end in (0..<5).map { start + Double($0) * (end - start) / 5 } }
    }

    /// The pages on the screen, as `PdfPages` puts them there, across the room, or each `whole` upright, and placed.
    private func shown(_ pdf: PdfController, whole: Bool = false) async throws -> BarPdfView {
        let view = BarPdfView(), window = UIWindow(frame: CGRect(x: 0, y: 0, width: whole ? 834 : 1_180, height: whole ? 1_100 : 700))
        view.displaysPageBreaks = true
        view.pageBreakMargins = PdfPages.margins
        view.apply(PageViewSettings.Shown(turning: .pages, size: whole ? .page : .width, ahead: false))
        view.document = pdf.document
        pdf.view = view
        try view.open(at: XCTUnwrap(pdf.start))
        view.frame = window.bounds
        window.addSubview(view)
        window.isHidden = false
        addTeardownBlock { @MainActor in window.isHidden = true }
        view.layoutIfNeeded()
        try await until("the pages placed") { view.alpha == 1 && view.rests.waiting == nil && view.rests.placed != nil }
        pdf.shown(first: view.first, last: view.first)
        return view
    }

    private func scroll(_ view: BarPdfView, by y: CGFloat) throws {
        let scroll = try XCTUnwrap(view.scroll)
        scroll.setContentOffset(CGPoint(x: scroll.contentOffset.x, y: scroll.contentOffset.y + y), animated: false)
    }

    private func turn(_ materials: PolkaPieceMaterials, to source: PolkaPieceMaterials.Source) async throws {
        if source == .pdf { materials.showPdf() } else { materials.showNotes() }
        try await until("\(source)") { materials.on == source }
    }

    /// The first switch of a piece too, whose PDF nobody has read yet.
    func testTheLineOfTheNotesKeepsItsHeightOnThePdfAndBack() async throws {
        let (_, materials, pdf, _) = try await opened()
        let starts = try XCTUnwrap(materials.pages?.starts), second = Self.lines(of: starts)[11]
        notes.now = ScoreLineStand(tick: second, y: 300)
        XCTAssertNil(pdf.document)
        try await turn(materials, to: .pdf)
        guard case .line(let stand)? = pdf.start else { return XCTFail("not at a line: \(String(describing: pdf.start))") }
        XCTAssertEqual([stand.page, Int(stand.y)], [3, 300])
        XCTAssertEqual(stand.middle * 842, 250, accuracy: 6, "the second of its lines")

        let view = try await shown(pdf)
        let seen = try XCTUnwrap(view.lineInMiddle(of: [3: [(0.05, 0.15), (stand.middle, stand.middle), (0.45, 0.55)]]))
        XCTAssertEqual(seen.number, 1)
        XCTAssertEqual(seen.stand.y, 300, accuracy: 1)
        XCTAssertFalse(view.moved)
        try await turn(materials, to: .notes)
        XCTAssertEqual(notes.brought, [], "nobody moved the pages: the notes are as they were")

        try scroll(view, by: 290)
        XCTAssertTrue(view.moved)
        try await turn(materials, to: .pdf)
        try await turn(materials, to: .notes)
        let brought = try XCTUnwrap(notes.brought.first)
        XCTAssertEqual(brought.tick, Self.lines(of: starts)[12] + (starts[3] - starts[2]) / 10, accuracy: 1, "the third line, by its middle")
    }

    /// Notes just read, shown for the first time (PD-17): from their beginning after a PDF that stands at its own, else at the line in
    /// view, though nobody moved the PDF; straight back the PDF is as it was.
    func testNotesJustReadBeginWhereTheirPdfDoes() async throws {
        for (page, down, whole, brought) in [(1, 0.0, true, 0), (1, 0.0, false, 0), (1, 0.4, false, 1), (3, 0.0, true, 1)] {
            let (_, materials, pdf, _) = try await opened(on: .pdf)
            notes.now = ScoreLineStand(tick: 0, y: 300)
            pdf.open(at: .left(PdfViewState(place: ViewAnchor(key: Double(page), fraction: down))))
            let view = try await shown(pdf, whole: whole), left = try XCTUnwrap(view.viewState()), before = notes.brought.count
            XCTAssertFalse(view.moved)
            XCTAssertEqual(view.atStart, brought == 0, "page \(page), \(down) down it, whole: \(whole)")
            try await turn(materials, to: .notes)
            XCTAssertEqual(notes.brought.count - before, brought, "page \(page), \(down) down it, whole: \(whole)")
            // `part` keeps how both stand a moment after.
            try await Task.sleep(for: .milliseconds(100))
            try await turn(materials, to: .pdf)
            XCTAssertEqual(pdf.start, .left(left), "page \(page), \(down) down it, whole: \(whole)")
        }
    }

    /// Turned on and back to the first page's top, the PDF stands at its beginning again.
    func testNotesJustReadBeginAfterAPdfTurnedBack() async throws {
        let (_, materials, pdf, _) = try await opened(on: .pdf)
        pdf.open(at: .left(PdfViewState(place: ViewAnchor(key: 1, fraction: 0))))
        let view = try await shown(pdf, whole: true)
        for (by, page) in [(1, 2), (-1, 1)] {
            view.turn(by)
            // A test's window has no scene, so no pass of UIKit's lays it out.
            view.layoutIfNeeded()
            try await until("page \(page) placed") { view.first == page && view.rests.waiting == nil && view.rests.placed?.page === view.document?.page(at: page - 1) }
            XCTAssertEqual(view.atStart, page == 1)
        }
        pdf.shown(first: 1, last: 1)
        view.ahead = PdfAheadView(UIImage(), over: view.bounds, width: 100, line: 0.5, page: 1, scale: 1)
        XCTAssertFalse(view.atStart, "the next page's top is read already")
        view.ahead = nil
        XCTAssertTrue(view.moved)
        try await turn(materials, to: .notes)
        XCTAssertEqual(notes.brought, [])
    }

    /// The change was seen while the sound had the notes: the pages turned after it bring the notes with them again.
    func testAChangeSeenWhileTheSoundPlaysIsNotKept() async throws {
        let (session, materials, pdf, _) = try await opened()
        let starts = try XCTUnwrap(materials.pages?.starts)
        notes.now = ScoreLineStand(tick: starts[1], y: 300)
        session.wire()
        await session.player.load(piece: session.piece.id)
        session.play()
        try await until("the notes sound") { session.playing }
        try await turn(materials, to: .pdf)
        session.tools.acts.toNotes()
        try await until("the notes with the change") { materials.on == .notes }
        session.play()
        try await until("the sound stopped") { !session.playing }
        try await turn(materials, to: .pdf)
        try scroll(try await shown(pdf), by: 290)
        try await turn(materials, to: .notes)
        XCTAssertEqual(notes.brought.count, 1)
    }

    /// A chosen place came into view only after the notes were back: it was chosen before, so the pages are as they were left.
    func testThePagesComeBackAsLeftUntilTheNotesOrTheirPlaceMove() async throws {
        let (_, materials, pdf, line) = try await opened()
        let starts = try XCTUnwrap(materials.pages?.starts)
        notes.now = ScoreLineStand(tick: starts[1], y: 300)
        try await turn(materials, to: .pdf)
        let view = try await shown(pdf)
        let left = try XCTUnwrap(view.viewState())
        line.part(place: .init(chosen: starts[1], shown: nil))
        var back = await line.start(sound: nil, place: .init(chosen: starts[1], shown: starts[1]))
        for _ in 0..<100 where back != .left(left) {
            try await Task.sleep(for: .milliseconds(20))
            back = await line.start(sound: nil, place: .init(chosen: starts[1], shown: starts[1]))
        }
        XCTAssertEqual(back, .left(left))
        let chosen = await line.start(sound: nil, place: .init(chosen: starts[2], shown: nil))
        XCTAssertEqual(chosen?.page, 2)
        XCTAssertNotEqual(chosen, .left(left), "another place chosen")
        notes.now = ScoreLineStand(tick: starts[3], y: 300)
        let moved = await line.start(sound: nil, place: .init(chosen: starts[1], shown: nil))
        XCTAssertEqual(moved?.page, 4, "the notes moved")
        notes.showsTwo = true
        let two = await line.start(sound: nil, place: .init(chosen: starts[1], shown: nil))
        XCTAssertNil(two, "both pages whole: no line is the one in view")
    }

    private func until(_ what: String, _ holds: () -> Bool) async throws {
        for _ in 0..<500 where !holds() { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertTrue(holds(), what)
    }
}
