import PDFKit
import SwiftUI
import XCTest
@testable import MotiffLab

/// The PDF of a piece with notes over them (#1134; kit rules, «У пьесы есть и PDF, и ноты, открыт PDF (PS-12)»): where each
/// view opens after the other, that nothing sounds over the pages, and what brings the notes back.
@MainActor
final class PolkaPdfBesideTests: XCTestCase {
    /// Five pages of four bars of 1000 ticks.
    private let pages = PageMap(starts: [0, 4000, 8000, 12000, 16000])

    // MARK: - Where a view opens

    func testThePdfOpensAtThePageWithWhatTheNotesShow() {
        func page(sound: Double? = nil, place: Range<Double>? = nil, view: Range<Double>? = 5000..<9000, met: Int? = nil) -> Int? {
            PolkaPdfBeside.page(pages, sound: sound, place: place, view: view, met: met)
        }
        XCTAssertEqual(page(), 2, "the first bar in view")
        XCTAssertEqual(page(place: 8000..<9000), 3, "the place, while it is in view")
        XCTAssertEqual(page(place: 16000..<17000), 2, "a place elsewhere is not what the notes show")
        XCTAssertEqual(page(sound: 12500, place: 8000..<9000), 4, "the sound goes before the place")
        XCTAssertEqual(page(met: 3), 3, "the page the notes were brought to, its start still in view")
        XCTAssertEqual(page(met: 5), 2)
        XCTAssertNil(page(view: nil), "the notes' view is not known yet")
        XCTAssertNil(PolkaPdfBeside.page(PageMap(starts: [0]), sound: 9, place: nil, view: 0..<9, met: nil), "nothing is known of the pages")
    }

    func testTheNotesComeBackWhereThePagesWereTurnedTo() {
        XCTAssertEqual(PolkaPdfBeside.tick(pages, turned: true, shown: 3...3, of: 5, met: 1), 8000)
        XCTAssertNil(PolkaPdfBeside.tick(pages, turned: true, shown: 3...4, of: 5, met: 3), "turned back, or brought back by a change made in the notes")
        XCTAssertNil(PolkaPdfBeside.tick(pages, turned: true, shown: 4...5, of: 5, met: 5), "the last page shows with the one before it")
        XCTAssertEqual(PolkaPdfBeside.tick(pages, turned: true, shown: 2...3, of: 5, met: 3), 4000, "one page back is another view")
        XCTAssertNil(PolkaPdfBeside.tick(pages, turned: false, shown: 3...3, of: 5, met: 4), "no page was turned: the notes as they were")
        XCTAssertNil(PolkaPdfBeside.tick(PageMap(starts: [0]), turned: true, shown: 3...3, of: 5, met: 1), "nothing is known of the pages")
    }

    // MARK: - A piece with both

    /// The example's notes with a PDF of five pages, opened as the library opens it, with the notes' session wired.
    private func opened(on source: PolkaPieceMaterials.Source = .notes) async throws -> (session: PolkaPieceSession, materials: PolkaPieceMaterials, beside: PolkaPdfBeside) {
        let saved = await PdfSeed.saveWithNotes(pages: 5, language: "en")
        let file = try XCTUnwrap(saved)
        addTeardownBlock { try? FileManager.default.removeItem(at: file) }
        let piece = try await OpenPiece.open(fileName: file.lastPathComponent, data: Data(contentsOf: file), language: "en").get()
        let session = PolkaPieceSession(piece: piece), materials = PolkaPieceMaterials(piece: piece, on: source), beside = PolkaPdfBeside()
        addTeardownBlock { @MainActor in
            session.player.shutdown()
            _ = MusicCore.close(piece: piece.id)
        }
        beside.wire(session, materials)
        return (session, materials, beside)
    }

    func testThePdfKeptInAPieceWithNotesIsReadAndOpensAtThePageAskedFor() async throws {
        let (session, materials, beside) = try await opened()
        XCTAssertEqual(materials.pages?.starts.count, 5)
        XCTAssertFalse(session.piece.isDocument)
        let pdf = try XCTUnwrap(beside.session?.pdf)
        pdf.open(at: 4)
        await beside.session?.appeared()
        XCTAssertEqual(pdf.pageCount, 5)
        XCTAssertEqual(pdf.startPage, 4, "asked for before the PDF was read")
        pdf.open(at: 9)
        XCTAssertEqual(pdf.startPage, 5, "past the last")
        XCTAssertEqual(pdf.page, 5, "not the page of the view before")
    }

    /// Andrei, 26.12, № 28: «У PDF никакого проигрывания не должно быть».
    func testTheSwitchToThePdfStopsTheSoundAndTheNotesComeBackSilent() async throws {
        let (session, materials, beside) = try await opened()
        await session.player.load(piece: session.piece.id)
        session.play()
        try await until("the notes sound") { session.player.state == .playing }
        materials.showPdf()
        try await until("the PDF") { materials.on == .pdf }
        XCTAssertNil(materials.shown, "no recording")
        session.coverNotes(.pdf)
        XCTAssertTrue(session.score.covered)
        try await until("no sound over the pages") { session.player.state == .stopped }
        let stood = session.player.tick
        materials.showNotes()
        try await until("the notes back") { materials.on == .notes }
        session.coverNotes(nil)
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(session.player.state, .stopped, "nothing starts by itself")
        XCTAssertEqual(session.player.tick, stood, "the cursor where the sound was stopped")
        XCTAssertNotNil(beside.session, "the pages stay read")
    }

    /// The window «Падающие ноты» is not over the PDF: its button there brings the notes with the lanes back, in the view they
    /// were left in, and closed they lead to the PDF again.
    func testTheFallingNotesComeBackFromOverThePdf() async throws {
        let (session, materials, beside) = try await opened()
        await session.player.load(piece: session.piece.id)
        let window = session.tools.window
        session.pressFalling()
        window.show(.hands)
        materials.showPdf()
        try await until("the PDF") { materials.on == .pdf }
        session.coverNotes(.pdf)
        XCTAssertFalse(window.open, "not lit over the pages")
        await beside.session?.appeared()
        beside.session?.pdf.open(at: 4)
        beside.session?.openFalling()
        try await until("the notes") { materials.on == .notes }
        XCTAssertEqual(window.shown, .hands)
        XCTAssertEqual(beside.met, 4, "the sheet stands at the window's place, not at the page's middle line")
        let start = try XCTUnwrap(materials.pages?.starts[3])
        // With no place the lanes fall from the page in view.
        try await until("the cursor at the page") { abs(session.player.tick - start) < 1 }
        session.pressFalling()
        XCTAssertFalse(window.open)
        try await until("the PDF again") { materials.on == .pdf }
    }

    /// PD-18: a bar in doubt touched in the notes opens the PDF at its page, wherever the notes stand; the switch after it opens
    /// by its own rule again.
    func testABarInDoubtOpensThePdfAtItsPage() async throws {
        let (session, materials, beside) = try await opened()
        let starts = try XCTUnwrap(materials.pages?.starts), pdf = try XCTUnwrap(beside.session?.pdf)
        await beside.session?.appeared()
        let doubts = session.score.doubts
        await doubts.show([CheckShelf.DoubtfulBar(bar: 9, span: starts[3]..<starts[3] + 480)],
                          [UnreadPage(page: 2, bar: 4, tick: starts[1], after: false)], on: RecordingScorePage())
        doubts.took(.checkFlag(9))
        try await until("the PDF") { materials.on == .pdf }
        XCTAssertEqual([pdf.startPage, beside.met], [4, 4])
        materials.showNotes()
        try await until("the notes") { materials.on == .notes }
        doubts.took(.unreadPage(2))
        try await until("the PDF again") { materials.on == .pdf }
        XCTAssertEqual(pdf.startPage, 2)
        materials.showNotes()
        try await until("the notes again") { materials.on == .notes }
        materials.showPdf()
        try await until("the PDF by the switch") { materials.on == .pdf }
        XCTAssertNil(beside.met, "the page asked for once is not asked for again: nothing is known of the notes' view")
        let pictures = await PdfPictures.urls(ofPages: [2, 9], in: session.piece.id, width: 100)
        XCTAssertEqual(Array(pictures.keys), [2], "none for a page the PDF has not")
        XCTAssertEqual(pictures[2]?.hasPrefix("data:image/jpeg;base64,"), true)
    }

    /// PD-17: a piece whose notes were just read opens on its PDF, and the notes come at the page in view, turned or not.
    func testAPieceOpenedOnItsPdfShowsTheNotesOfThePageInView() async throws {
        let (_, materials, beside) = try await opened(on: .pdf)
        XCTAssertEqual(materials.on, .pdf)
        let pages = try XCTUnwrap(beside.session)
        pages.pdf.shown(first: 3, last: 4)
        materials.showNotes()
        try await until("the notes") { materials.on == .notes }
        XCTAssertEqual(beside.met, 3)
    }

    /// Kit rules, «PDF: все состояния»: beside a panel the first of the two stays, and both come back as it closes; not after
    /// a turn by hand.
    func testThePairComesBackAsAPanelBesideItCloses() async throws {
        let (_, _, beside) = try await opened()
        let pages = try XCTUnwrap(beside.session)
        await pages.appeared()
        let view = BarPdfView()
        view.document = pages.pdf.document
        pages.pdf.view = view
        // The pages in view told, as `PdfPages` tells them.
        func settle() throws {
            let shown = try XCTUnwrap(view.pagesShown)
            pages.pdf.shown(first: shown.first, last: shown.last)
        }
        func panel(_ open: Bool) throws {
            view.apply(PdfViewSettings().shown(landscape: true, alone: open), beside: open)
            try settle()
        }
        try panel(false)
        view.showView(2)
        try settle()
        try panel(true)
        XCTAssertEqual(pages.pdf.inView, 2...2, "the first of the two")
        try panel(false)
        XCTAssertEqual(pages.pdf.inView, 2...3)

        try panel(true)
        pages.pdf.turn(to: 3)
        try settle()
        try panel(false)
        XCTAssertEqual(pages.pdf.inView, 3...4, "turned by hand")
    }

    /// Andrei, 26.12, № 8, 26: neither the title nor «PDF | Ноты» moves as the switch is pressed. The title is in the middle of
    /// the bar, and what stands after the switch is as wide over both.
    func testTheTitleAndTheSwitchStandStillInBothViews() async throws {
        let (session, materials, beside) = try await opened()
        let pages = try XCTUnwrap(beside.session)
        XCTAssertTrue(materials.paired, "«PDF | Ноты»")
        for size in [DynamicTypeSize.large, .accessibility5] {
            let notes = PolkaPieceHeader(session: session, hiding: session.tools.hiding, landscape: true, details: nil, materials: materials,
                                         settings: nil, phrases: {}, whole: {}, bookmarksOpen: false, bookmarks: {}, contents: {},
                                         takes: {}, touches: {}, pencil: { _ in }, back: {})
            let pdf = PolkaPdfHeader(session: pages, room: PolkaPdfRoom(landscape: true, narrow: false), details: nil, materials: materials,
                                     settings: nil, back: {})
            XCTAssertEqual(OfferedSize.of(notes, width: nil, at: size).width, OfferedSize.of(pdf, width: nil, at: size).width, accuracy: 0.5, "\(size)")
        }
        XCTAssertEqual(PolkaTopBarRow.title(200, middle: 600, from: 50, to: 900), 500, "in the middle of the bar")
        XCTAssertEqual(PolkaTopBarRow.title(500, middle: 400, from: 50, to: 600), 100, "moved from the controls")
        XCTAssertEqual(PolkaTopBarRow.title(550, middle: 400, from: 50, to: 600), 50, "as wide as its room")
    }

    /// IN-04, IN-12: a button both shelves have stands in one place. Over the PDF the sound, the repeat and the hands leave theirs
    /// empty, the pages stand in the room of the place and its arrows, and the metronome's tempo as the speed; so the two shelves fold alike.
    func testTheShelfIsOfOneSizeInBothViews() async throws {
        let (session, _, beside) = try await opened()
        let pages = try XCTUnwrap(beside.session)
        await pages.appeared()
        pages.pdf.shown(first: 1, last: 2)
        session.player.tempo.reading = TempoReading(perMinute: 72, source: "notated", piecePerMinute: 72, pieceSource: "notated")
        func shelf(_ pages: PolkaPdfSession?) -> PolkaPieceShelf {
            PolkaPieceShelf(session: session, pages: pages, placePanel: .constant(false), labelling: .constant(false),
                            panel: .constant(PolkaOpenPanel()), name: { _ in })
        }
        for size in [DynamicTypeSize.large, .accessibility1, .accessibility5] {
            // 348: beside the way back (NE-27).
            for width in [nil, 348, 320, 0] as [CGFloat?] {
                let place = PolkaShelfMiddle {
                    PolkaShelfArrow(way: .back, title: "", leads: nil, why: "") {}
                } place: {
                    PolkaPlaceBlock(place: .offered(name: "Такты 9–16", bars: "", own: false), spoken: "")
                } forward: {
                    PolkaShelfArrow(way: .forward, title: "", leads: nil, why: "") {}
                }
                let shown = PolkaPdfShelfMiddle(session: pages, pdf: pages.pdf)
                XCTAssertEqual(OfferedSize.of(place, width: width, at: size).width, OfferedSize.of(shown, width: width, at: size).width,
                               accuracy: 0.5, "the middle, \(String(describing: width)) at \(size)")
            }
            // As wide as it wants (nil), a larger text widens the notes' number (NT-02, 108) more than the metronome's (PS-09, 72).
            for width in (size == .large ? [nil] : []) + [1_194, 834, 507, 375, 320] as [CGFloat?] {
                let notes = OfferedSize.of(shelf(nil), width: width, at: size), pdf = OfferedSize.of(shelf(pages), width: width, at: size)
                XCTAssertEqual(notes.width, pdf.width, accuracy: 0.5, "\(String(describing: width)) at \(size)")
                // At the accessibility sizes a row is as high as the words under the tempo, which are not the same.
                if size == .large { XCTAssertEqual(notes.height, pdf.height, accuracy: 0.5, "\(String(describing: width))") }
            }
            let speed = PolkaSpeedControl(percent: .constant(70), text: session.text, hint: "", isOpen: .constant(false))
            for width in [nil, 0] as [CGFloat?] {
                XCTAssertEqual(OfferedSize.of(speed, width: width, at: size).width,
                               OfferedSize.of(PolkaPdfTempo(text: session.text) {}, width: width, at: size).width, accuracy: 0.5, "\(size)")
            }
        }
    }

    /// Controls with a long name (a recording's) are cut before they take the title's room or the way back's.
    func testLongControlsLeaveTheTitleAndTheWayBackTheirRoom() async throws {
        final class Seen { var title = CGRect.zero, controls = CGRect.zero }
        let seen = Seen()
        let bar = PolkaTopBarRow {
            Color.clear.frame(width: 44, height: 44)
            Text("К Элизе").onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { seen.title = $0 }
            ZStack {}
            Text(String(repeating: "Очень длинное название записи ", count: 6)).lineLimit(1)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { seen.controls = $0 }
            ZStack {}
        }
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 600, height: 200))
        window.rootViewController = UIHostingController(rootView: bar.frame(width: 600, height: 52))
        window.isHidden = false
        window.layoutIfNeeded()
        try await until("the bar laid out") { seen.title.width > 0 && seen.controls.width > 0 }
        XCTAssertGreaterThanOrEqual(seen.title.minX, 44)
        XCTAssertGreaterThanOrEqual(seen.controls.minX, seen.title.maxX)
        XCTAssertLessThanOrEqual(seen.controls.maxX, 600.5)
    }

    /// Andrei, 26.12, № 23: a held finger selected the words printed on the page. A touch of a page goes no deeper than the
    /// scroll view, and nothing there or above it waits for a hold.
    func testAHeldFingerSelectsNothingOnAPage() async throws {
        let (_, _, beside) = try await opened()
        let pages = try XCTUnwrap(beside.session)
        await pages.appeared()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 800, height: 1000)), view = BarPdfView(frame: window.bounds)
        window.addSubview(view)
        window.isHidden = false
        view.document = pages.pdf.document
        view.layoutIfNeeded()
        let scroll = try XCTUnwrap(view.scroll)
        for y in stride(from: 100.0, to: 1000, by: 200) { XCTAssertIdentical(view.hitTest(CGPoint(x: 400, y: y), with: nil), scroll, "\(y)") }
        // What a hold or a tap and a half begins; the scroll view's own is its indicator's knob, a drag's is its interaction's.
        for (name, host) in [("the pages", view), ("their scroll view", scroll)] as [(String, UIView)] {
            XCTAssertFalse(host.interactions.contains { ($0 as? UIDragInteraction)?.isEnabled == true }, "a drag from \(name)")
            let holds = (host.gestureRecognizers ?? []).filter(\.isEnabled)
                .filter { $0 is UILongPressGestureRecognizer || "\(type(of: $0))".contains("TapAndAHalf") }.map { "\(type(of: $0))" }
            XCTAssertEqual(holds.filter { !$0.contains("Knob") && !$0.contains("DragLift") }, [], name)
        }
    }

    func testTheWayToTheNotesIsNoLongerOfferedOverThem() async throws {
        let (session, materials, _) = try await opened()
        materials.showPdf()
        try await until("the PDF") { materials.on == .pdf }
        session.show(PolkaSessionNotice(text: "Choose a place", offer: .openNotes))
        materials.showNotes()
        try await until("the notes back") { materials.on == .notes }
        XCTAssertNil(session.told.notice)
    }

    func testAPieceWithoutAPdfHasNoPages() async throws {
        let piece = OpenPiece(id: 0, title: "Notes", pages: [], timemap: "")
        let materials = PolkaPieceMaterials(piece: piece), beside = PolkaPdfBeside()
        beside.wire(PolkaPieceSession(piece: piece), materials)
        XCTAssertNil(beside.session)
        materials.showPdf()
        XCTAssertEqual(materials.on, .notes)
        XCTAssertEqual(PolkaPieceMaterials(piece: piece, on: .pdf).on, .notes, "nor does it open on them")
    }

    private func until(_ what: String, _ holds: () -> Bool) async throws {
        for _ in 0..<500 where !holds() { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertTrue(holds(), what)
    }
}
