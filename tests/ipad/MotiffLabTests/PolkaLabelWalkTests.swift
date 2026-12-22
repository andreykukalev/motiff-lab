import XCTest

@testable import MotiffLab

/// Walking a label on the piece's screen (kit «Полка», «Метки приёмов»; brief 4.11.11; canvas T-04; review of #1077):
/// the place a walk comes to is a new place with its way back in the open strip, and the walk changes neither the
/// place the piece was left at (PolkaPieceLife `leavingNow`) nor the phrase for «Продолжить с фразы N»
/// (`rememberPlace`); a place the musician makes ends the walk, and both are kept again. And a labelled place's
/// element for VoiceOver opens its sign's menu as a tap on the sign does. The kit's piece, its phrases marked
/// (KitPiece.phraseEnds), on a session wired as the screen wires it.
@MainActor
final class PolkaLabelWalkTests: XCTestCase {
    private var folder: URL?
    private var session: PolkaPieceSession?

    override func tearDown() async throws {
        if let session {
            session.player.shutdown()
            _ = MusicCore.close(piece: session.piece.id)
        }
        if let folder { try? FileManager.default.removeItem(at: folder) }
        session = nil
        folder = nil
        try await super.tearDown()
    }

    /// The kit's piece saved to a project file and open on a session, its three phrases read; the phrase to go on
    /// from is kept from now on, as once the screen has opened.
    private func opened() async throws -> (session: PolkaPieceSession, units: [PhraseUnit]) {
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        var piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "ru", title: example.title).get()
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        self.folder = folder
        let url = ProjectFiles.newURL(for: example.title, in: folder)
        try await ProjectFiles.save(piece: piece.id, to: url)
        piece.file = url
        KitPiece.markPhrases(of: piece.id)
        let session = PolkaPieceSession(piece: piece)
        self.session = session
        session.score.scorePage = RecordingScorePage()
        session.score.show(piece, dark: false)
        await session.player.load(piece: piece.id)
        session.wire()
        await session.score.selectionModel.loadPhrases(of: piece.id)
        session.phrases.pieceOpened(in: try XCTUnwrap(UserDefaults(suiteName: "PolkaLabelWalkTests")))
        let units = try XCTUnwrap(session.score.selectionModel.phrases?.units)
        XCTAssertEqual(units.count, 3, "the kit's three phrases")
        return (session, units)
    }

    /// A walk along «сексты» that stands at the phrase `unit`, the place a tap on its number selects.
    private func walk(to unit: PhraseUnit) -> PolkaLabelWalk {
        let span = PhrasePlace(unit: unit).span
        let place = LabelPlaceRef(project: "kit", onset: Int(span.lowerBound), end: Int(span.upperBound), at: "2026-12-14T09:00:00Z")
        return PolkaLabelWalk(label: "сексты", order: .pieces, place: place)
    }

    /// Waits until `holds`, for what a touch starts and a task finishes; fails with `what` after five seconds.
    private func eventually(_ what: String, _ holds: () -> Bool) async throws {
        for _ in 0..<200 where !holds() {
            try await Task.sleep(for: .milliseconds(25))
        }
        XCTAssertTrue(holds(), what)
    }

    /// The place the piece was left at, as music-core keeps it; nil with none.
    private func leftAt(_ piece: Int32) async -> Range<Double>? {
        let answer = await MusicCore.run { PieceCore(piece: piece).send(.resume) }
        return ResumePlace(answer: answer)?.passage
    }

    /// Leaves the screen and waits for the piece's file to be written.
    private func leave(_ session: PolkaPieceSession) async {
        let written = expectation(description: "the file written as the screen went")
        session.disappeared { _ in written.fulfill() }
        await fulfillment(of: [written], timeout: 10)
    }

    func testAWalkKeepsThePhraseToGoOnFrom() async throws {
        let (session, units) = try await opened()
        await session.score.selectionModel.rememberPhrase(in: session.piece.id, at: units[0].onset)
        XCTAssertEqual(session.score.selectionModel.phrases?.rememberedPlace?.unit.number, 1)

        await session.labels.arrive(at: walk(to: units[1]))
        XCTAssertNotNil(session.labels.heldWalk, "the walk holds the place it came to")
        XCTAssertEqual(session.phrases.place?.unit.number, 2, "which is an own phrase")
        XCTAssertTrue(session.strip.isOpen, "the strip opens with the walk's ways on")
        // What would keep the phrase is a task of its own: given its time, then the phrases read again.
        try await Task.sleep(for: .milliseconds(300))
        await session.score.selectionModel.loadPhrases(of: session.piece.id)
        XCTAssertEqual(session.score.selectionModel.phrases?.rememberedPlace?.unit.number, 1, "«Продолжить с фразы 1» stays")
    }

    func testAWalkKeepsThePlaceThePieceWasLeftAt() async throws {
        let (session, units) = try await opened()
        let id = session.piece.id
        let before = PhrasePlace(unit: units[0]).span
        let request = ResumePlace.saveRequest(id: nil, passage: before, at: before.lowerBound, focused: false, tempoPercent: 100,
                                              hands: nil, loop: true, now: Date())
        _ = await MusicCore.run { PieceCore(piece: id).send(.resumeSave, request) }
        let kept = await leftAt(id)
        XCTAssertEqual(kept, before)

        await session.labels.arrive(at: walk(to: units[1]))
        XCTAssertNotNil(session.labels.heldWalk)
        await leave(session)
        let after = await leftAt(id)
        XCTAssertEqual(after, before, "the piece opens next time where the musician worked on it themself")
    }

    func testAPlaceOfTheMusiciansOwnEndsTheWalkAndIsKeptAgain() async throws {
        let (session, units) = try await opened()
        let id = session.piece.id
        await session.labels.arrive(at: walk(to: units[1]))
        XCTAssertNotNil(session.labels.heldWalk)

        let own = PhrasePlace(unit: units[2])
        session.phrases.choose(own)
        try await eventually("the phrase chosen is the place") { session.phrases.place == own }
        XCTAssertNil(session.labels.heldWalk, "a place the musician makes is theirs")
        XCTAssertFalse(session.labels.walkBringsBack)
        try await eventually("the phrase to go on from is kept again") {
            session.score.selectionModel.phrases?.rememberedPlace?.unit.number == 3
        }
        await leave(session)
        let after = await leftAt(id)
        XCTAssertEqual(after, own.span, "and so is the place the piece was left at")
    }

    func testTheStripBringsBackThePlaceBeforeTheWalk() async throws {
        let (session, units) = try await opened()
        let before = PhrasePlace(unit: units[0])
        session.phrases.choose(before)
        try await eventually("the musician's own place") { session.phrases.place == before }
        XCTAssertFalse(session.labels.walkBringsBack, "no walk yet")

        await session.labels.arrive(at: walk(to: units[1]))
        XCTAssertTrue(session.labels.walkBringsBack, "«Вернуть прежнее» stands in the strip while the walk holds the place")
        session.closeNotice()
        session.labels.bringBackFromWalk()
        try await eventually("the place before the walk is back, the notice gone or not") { session.phrases.place == before }
        XCTAssertNil(session.labels.heldWalk)
        XCTAssertFalse(session.labels.walkBringsBack)
    }

    func testALabelledPlacesElementOpensItsSignsMenuAndChoosesThePlace() async throws {
        let (session, units) = try await opened()
        let place = PhrasePlace(unit: units[1]).span
        let frame = CGRect(x: 288, y: 256, width: 44, height: 44)
        session.labels.signTapped(place, at: frame)
        XCTAssertEqual(session.labels.menu, PolkaPieceLabelsModel.Menu(place: place, sign: frame), "the menu at the element")
        try await eventually("the place is chosen") { session.labels.placeTicks == place }
        XCTAssertNotNil(session.labels.menu, "and the menu stays for its place")
        session.labels.signTapped(place, at: frame)
        XCTAssertNil(session.labels.menu, "touched again, the menu closes")
    }

    /// Where the screen names the chosen place (reviews of #1081 and #1084): a panel's row and the title of «Метка
    /// приёма» write its bars in numerals; VoiceOver hears the row's bars in words.
    func testThePlacesRowAndTheLabelsTitleWriteNumeralsAndTheRowIsSaidInWords() async throws {
        let (session, units) = try await opened()
        let own = PhrasePlace(unit: units[1])
        session.phrases.choose(own)
        try await eventually("the phrase chosen is the place") { session.phrases.place == own }
        let chosen = try XCTUnwrap(session.score.selectionModel.selection)
        let bars = session.placeWords.bars(chosen.firstBar, chosen.lastBar)
        let said = session.placeWords.spoken(chosen.firstBar, chosen.lastBar)
        XCTAssertEqual(bars, barsSpan(chosen.firstBar, chosen.lastBar, pickupBeat: session.player.barBeats.pickupBeat), "numerals alone")
        XCTAssertEqual(said, barsText(chosen.firstBar, chosen.lastBar, session.text), "the words, in the app's language")

        let row = session.panelPlace(chosen)
        XCTAssertTrue(row.handwritten, "the musician's own phrase")
        XCTAssertEqual(row.bars, bars)
        XCTAssertEqual(row.said, "\(row.name), \(said)")
        XCTAssertEqual(PolkaPieceLabelButton.title(session), session.text.format("polkaPiece.label.title.place", bars))
        let signs = PolkaSignWords.title((chosen.firstBar, chosen.lastBar), words: session.placeWords)
        XCTAssertEqual(signs.shown, session.text.format("polkaPiece.signs.in", bars))
        XCTAssertEqual(signs.spoken, session.text.format("polkaPiece.signs.in.spoken", said))
    }
}
