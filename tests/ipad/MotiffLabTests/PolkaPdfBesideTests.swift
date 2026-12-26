import PDFKit
import XCTest
@testable import MotiffLab

/// The PDF of a piece with notes over them (#1134; kit rules, «У пьесы есть и PDF, и ноты, открыт PDF (PS-12)»): where each
/// view opens after the other, that the notes' sound goes on under the pages, and what brings the notes back.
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

    func testWithNoPlacePlayStartsOnThePagesInView() {
        XCTAssertEqual(PolkaPdfSound.start(pages, cursor: 0, shown: 3...4), 8000)
        XCTAssertNil(PolkaPdfSound.start(pages, cursor: 13000, shown: 3...4), "the cursor is on a page in view")
        XCTAssertNil(PolkaPdfSound.start(pages, cursor: 0, shown: 0...0), "no page is in view yet")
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

    func testTheSwitchOpensThePdfAndTheNotesSoundOnUnderIt() async throws {
        let (session, materials, beside) = try await opened()
        await session.player.load(piece: session.piece.id)
        session.play()
        try await until("the notes sound") { session.player.state == .playing }
        materials.showPdf()
        try await until("the PDF") { materials.on == .pdf }
        XCTAssertNil(materials.shown, "no recording")
        session.coverNotes(.pdf)
        XCTAssertTrue(session.score.covered)
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(session.player.state, .playing, "PS-12: the working notes sound")
        materials.showNotes()
        try await until("the notes back") { materials.on == .notes }
        XCTAssertNotNil(beside.session, "the pages stay read")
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

    /// PS-12: the pages turn by themselves. The sound starts on the pages in view and brings the next ones as it comes there;
    /// turned away from, they wait for its next page.
    func testThePagesFollowTheSound() async throws {
        let (session, materials, beside) = try await opened()
        let starts = try XCTUnwrap(materials.pages?.starts), pages = try XCTUnwrap(beside.session)
        session.wire()
        await session.player.load(piece: session.piece.id)
        await pages.appeared()
        let view = BarPdfView()
        view.apply(PdfViewSettings().shown(landscape: false))
        view.document = pages.pdf.document
        pages.pdf.view = view
        view.showView(2)
        pages.pdf.shown(first: 2, last: 2)

        session.coverNotes(.pdf)
        session.play()
        try await until("the sound on page 2") { session.playing && session.player.tick >= starts[1] }
        XCTAssertLessThan(session.player.tick, starts[2])
        XCTAssertEqual(view.first, 2, "no turn to where the cursor stood before")
        try await until("both views with the sound, on a page in view too") { beside.met == 2 }
        session.player.go(to: starts[3], play: false)
        try await until("page 4 with the sound") { view.first == 4 }
        pages.pdf.shown(first: 4, last: 4)
        view.showView(1)
        pages.pdf.shown(first: 1, last: 1)
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(view.first, 1, "turned away by hand")
        session.player.go(to: starts[4], play: false)
        try await until("page 5 with the sound") { view.first == 5 }
        XCTAssertEqual(beside.met, 5)
        view.showView(1)
        pages.pdf.shown(first: 1, last: 1)
        let acts = PolkaActState(session: session, beside: nil), before = acts.now([.sound])
        session.play()
        try await until("the sound stopped") { !session.playing }
        let back = await acts.putBack(before.values, cursor: before.cursor)
        XCTAssertTrue(back)
        try await until("the sound back") { session.playing }
        XCTAssertGreaterThanOrEqual(session.player.tick, starts[4], "where it was stopped, not on the pages in view")
        session.play()
        try await until("the sound stopped again") { !session.playing }
    }

    /// E-pdf-21: the iPad turned upright leaves one page of the two: the one that sounds, unless they were turned away.
    func testTheSoundingPageStaysAsTheIpadIsTurnedUpright() async throws {
        let (session, materials, beside) = try await opened()
        let starts = try XCTUnwrap(materials.pages?.starts), pages = try XCTUnwrap(beside.session)
        session.wire()
        await session.player.load(piece: session.piece.id)
        await pages.appeared()
        let view = BarPdfView()
        view.document = pages.pdf.document
        pages.pdf.view = view
        func turn(landscape: Bool) async throws {
            view.apply(PdfViewSettings().shown(landscape: landscape))
            pages.pdf.shown(first: view.first, last: landscape ? view.first + 1 : view.first)
            try await Task.sleep(for: .milliseconds(200))
        }
        session.coverNotes(.pdf)
        view.showView(2)
        try await turn(landscape: true)
        view.showView(2)
        pages.pdf.shown(first: 2, last: 3)
        session.play()
        try await until("the sound on page 2") { session.playing && session.player.tick >= starts[1] }
        session.player.go(to: starts[2], play: false)
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(view.first, 2, "page 3 is in view")
        try await turn(landscape: false)
        XCTAssertEqual(view.first, 3, "the page that sounds")
        pages.pdf.shown(first: 3, last: 3)

        try await turn(landscape: true)
        view.showView(1)
        pages.pdf.shown(first: 1, last: 2)
        try await Task.sleep(for: .milliseconds(200))
        try await turn(landscape: false)
        XCTAssertEqual(view.first, 1, "turned away by hand")
        session.play()
        try await until("the sound stopped") { !session.playing }

        try await turn(landscape: true)
        view.showView(2)
        pages.pdf.shown(first: 2, last: 3)
        try await Task.sleep(for: .milliseconds(200))
        try await turn(landscape: false)
        XCTAssertEqual(view.first, 3, "the page it was paused on, where Play goes on")

        try await turn(landscape: true)
        await materials.opensPdf()
        view.showView(1)
        pages.pdf.open(at: 1)
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(view.first, 1, "opened from the notes on another page, not on the one it was paused on")
    }

    /// Kit rules, «PDF: все состояния»: beside a panel the first of the two stays, wherever the sound was paused, and both
    /// come back as it closes; so they do after the sound went from one to the other, not after a turn by hand.
    func testThePairComesBackAsAPanelBesideItCloses() async throws {
        let (session, materials, beside) = try await opened()
        let starts = try XCTUnwrap(materials.pages?.starts), pages = try XCTUnwrap(beside.session)
        session.wire()
        await session.player.load(piece: session.piece.id)
        await pages.appeared()
        let view = BarPdfView()
        view.document = pages.pdf.document
        pages.pdf.view = view
        // The pages in view told, as `PdfPages` tells them, until none is turned by itself any more.
        func settle() async throws {
            for _ in 0..<3 {
                let shown = try XCTUnwrap(view.pagesShown)
                pages.pdf.shown(first: shown.first, last: shown.last)
                try await Task.sleep(for: .milliseconds(100))
            }
        }
        func panel(_ open: Bool) async throws {
            view.apply(PdfViewSettings().shown(landscape: true, alone: open), beside: open)
            try await settle()
        }
        session.coverNotes(.pdf)
        try await panel(false)
        view.showView(2)
        try await settle()
        session.player.go(to: starts[2], play: false)
        try await until("the cursor on page 3") { session.player.tick >= starts[2] }
        try await panel(true)
        XCTAssertEqual(pages.pdf.inView, 2...2, "the first of the two, though the sound was paused on the second")
        session.play()
        try await until("the sound from the pause") { session.playing }
        try await until("its page") { view.first == 3 }
        XCTAssertGreaterThanOrEqual(session.player.tick, starts[2], "not from the top of page 2")
        try await settle()
        session.play()
        try await until("the sound paused") { !session.playing }
        try await panel(false)
        XCTAssertEqual(pages.pdf.inView, 2...3)

        try await panel(true)
        session.player.go(to: starts[1], play: false)
        session.play()
        try await until("the sound on page 2") { session.playing && session.player.tick >= starts[1] }
        session.player.go(to: starts[2], play: false)
        try await until("page 3 with the sound") { view.first == 3 }
        try await settle()
        session.play()
        try await until("the sound stopped") { !session.playing }
        try await panel(false)
        XCTAssertEqual(pages.pdf.inView, 2...3, "the two before the panel")

        try await panel(true)
        pages.pdf.turn(to: 3)
        try await settle()
        try await panel(false)
        XCTAssertEqual(pages.pdf.inView, 3...4, "turned by hand")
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

    /// The sound came to another page while the PDF was still being read: it opens there.
    func testThePdfReadWhileTheNotesSoundOpensWithThem() async throws {
        let (session, materials, beside) = try await opened()
        let starts = try XCTUnwrap(materials.pages?.starts), pages = try XCTUnwrap(beside.session)
        session.wire()
        await session.player.load(piece: session.piece.id)
        pages.pdf.open(at: 1)
        session.play()
        try await until("the notes sound") { session.playing }
        session.player.go(to: starts[3], play: false)
        try await until("page 4 told") { pages.pdf.startPage == 4 }
        await pages.appeared()
        XCTAssertEqual(pages.pdf.startPage, 4, "not where it was asked for first")
        session.play()
        try await until("the sound stopped") { !session.playing }
    }

    func testSpacePlaysOverThePages() throws {
        let view = BarPdfView()
        let space = { view.keyCommands?.first { $0.input == " " && $0.modifierFlags.isEmpty } }
        XCTAssertNil(space(), "a PDF without notes has nothing to play")
        var played = 0
        view.plays = { played += 1 }
        let command = try XCTUnwrap(space())
        _ = view.perform(try XCTUnwrap(command.action), with: command)
        XCTAssertEqual(played, 1)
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

    /// What only the notes show is not opened over the PDF: its panel brings them back (PolkaPieceScreen).
    func testOnlyPanelsThatNeedNoNotesStandOverThePdf() {
        for panel in [PolkaPieceScreen.Panel.tools, .metronome, .takes, .assistant] { XCTAssertTrue(panel.standsOverPdf, "\(panel)") }
        for panel in [PolkaPieceScreen.Panel.place, .phrases, .rhythm, .rhythmFacts, .chords, .reading, .signs, .fingering] {
            XCTAssertFalse(panel.standsOverPdf, "\(panel)")
        }
    }

    private func until(_ what: String, _ holds: () -> Bool) async throws {
        for _ in 0..<500 where !holds() { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertTrue(holds(), what)
    }
}
