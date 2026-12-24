import XCTest

@testable import MotiffLab

/// «Другая тональность» on the iPad (version 1.10, spec «Другая тональность»; ScoreKey.swift, KeyMenuRow.swift,
/// KeyButton.swift): the key kept for each piece on this iPad, what every call that shows or plays the Notes is asked with,
/// the badge, the shelf's «Тональность» and its words (v1.13), what
/// «Тональность» reads of music-core, the PDF's way to the Notes, the Pen and the note editor on a moved view, the row on a
/// draft's view, «Сохранить в этой тональности», concert mode, a recording, «ДНК» and the Reference. The page's part:
/// tests/shared/page-ink-hidden.test.mjs; music-core's: KeyFacadeTests.
@MainActor
final class KeyViewTests: XCTestCase {
    /// A device of its own for each test, emptied after it.
    private lazy var defaults: UserDefaults = {
        let name = "KeyViewTests.\(UUID().uuidString)"
        let device = UserDefaults(suiteName: name) ?? .standard
        addTeardownBlock { device.removePersistentDomain(forName: name) }
        return device
    }()

    /// A request's fields, as music-core reads them.
    private func fields(_ request: String?) throws -> [String: Any] {
        try XCTUnwrap(facadeObject(try XCTUnwrap(request)))
    }

    /// Each piece keeps its own key on this iPad (`motiff.key.<id>`), beside its instrument; a view with no project id (a
    /// draft's view, notes shown over the piece) shows the notes as written and offers no row.
    func off_testTheKeyIsKeptPerPieceAndNotOfferedOnADraftsView() {
        XCTAssertEqual(KeyChoice.key("p1"), "motiff.key.p1")
        XCTAssertEqual(KeyChoice.saved("p1", in: defaults), KeyChoice(), "as written by default")
        let model = KeyViewModel(defaults: defaults)
        model.open("p1")
        XCTAssertTrue(model.offered)
        XCTAssertFalse(model.moved)
        XCTAssertTrue(model.choose(3))
        XCTAssertFalse(model.choose(3), "the key shown chosen again changes nothing")
        XCTAssertEqual(KeyChoice.saved("p1", in: defaults).semitones, 3)
        XCTAssertEqual(KeyChoice.saved("p2", in: defaults), KeyChoice(), "another piece has its own")
        XCTAssertEqual(GuitarChoice.saved("p1", in: defaults), GuitarChoice(), "the instrument is kept apart")

        let again = KeyViewModel(defaults: defaults)
        again.open("p1")
        XCTAssertEqual(again.shown, 3, "opened tomorrow, the same key")
        again.open(nil)
        XCTAssertFalse(again.offered, "a draft's view keeps its own key: no «Тональность»")
        XCTAssertEqual(again.shown, 0)
        XCTAssertFalse(again.choose(5))
    }

    /// «−½» and «+½» stop at an octave; the badge says the move with a true minus sign.
    func off_testTheStepsStopAtAnOctaveAndTheBadgeSaysTheMove() {
        XCTAssertEqual(KeyChoice(semitones: 11).stepped(by: 1).semitones, 12)
        XCTAssertEqual(KeyChoice(semitones: 12).stepped(by: 1).semitones, 12)
        XCTAssertEqual(KeyChoice(semitones: -12).stepped(by: -1).semitones, -12)
        let model = KeyViewModel(defaults: defaults)
        model.open("p1")
        XCTAssertTrue(model.choose(20))
        XCTAssertEqual(model.shown, 12, "never past an octave")
        XCTAssertEqual(KeyChoice.badge(3), "+3")
        XCTAssertEqual(KeyChoice.badge(-2), "\u{2212}2")
        XCTAssertEqual(KeyChoice.badge(12), "+12")
        XCTAssertNil(KeyChoice.badge(0), "no badge as written")
    }

    /// notation's "key" decodes into what «Тональность» shows: the names, the line and the circle by fifths.
    func off_testTheKeyAnswerDecodes() throws {
        let (request, text) = try XCTUnwrap(FacadeAnswerFixturesTests.answers("key", call: "notation").first)
        XCTAssertEqual(request?["semitones"] as? Int, 3)
        let key = try XCTUnwrap(FacadeAnswer.decode(NotationKeyAnswer.self, text, of: "notation")?.key)
        XCTAssertEqual(key.semitones, 3)
        XCTAssertEqual(key.original?.name, "A minor")
        XCTAssertEqual(key.original?.inferred, false)
        XCTAssertEqual(key.shown?.name, "C minor")
        XCTAssertEqual(key.written, "The piece is written in A minor")
        XCTAssertEqual(key.circle.count, 12)
        XCTAssertEqual(key.circle.first { $0.name == "C minor" }?.semitones, 3)
        XCTAssertEqual(key.circle.map(\.position).sorted(), Array(0..<12), "one key in each place of the circle")
        XCTAssertEqual(NotationKeyAnswer.CircleKey.position(fifths: -3), 9)
    }

    /// Concert mode follows the key chosen (spec «Другая тональность» 3, E-key-15): the render it draws, the page told
    /// concert mode, is of the notes moved (C minor's flats in every key signature), the key shown's layout, never the
    /// written pages.
    func off_testConcertModeShowsThePagesInTheKeyChosen() async throws {
        let example = try XCTUnwrap(KitPiece.example)
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        defer { _ = MusicCore.close(piece: piece.id) }
        let score = ScoreController()
        let page = RecordingScorePage()
        var drawn: [String]?
        var concert: Bool?
        page.called = { command, argument in
            let fields = argument as? [String: Any]
            if command == .show { drawn = fields?["pages"] as? [String] }
            if command == .concert { concert = fields?["on"] as? Bool }
        }
        score.scorePage = page
        score.show(piece, dark: false)
        let id = "key-view-tests-\(UUID().uuidString)"
        addTeardownBlock { UserDefaults.standard.removeObject(forKey: KeyChoice.key(id)) }
        score.keyModel.open(id)
        XCTAssertTrue(score.keyModel.choose(3))
        score.showConcert(true)
        await score.render()

        XCTAssertEqual(concert, true, "drawn in concert mode")
        let pages = try XCTUnwrap(drawn)
        func keyAccidentals(_ pages: [String]) -> Int {
            pages.map { $0.components(separatedBy: "class=\"keyAccid\"").count - 1 }.reduce(0, +)
        }
        XCTAssertGreaterThan(keyAccidentals(pages), keyAccidentals(piece.pages), "C minor's three flats, not A minor's none")
        let a4 = Engraver.a4(evenBars: DeviceSettings.shared.isOn("score.evenBars"))
        let moved = try await score.largerNotes.engraving(a4, of: piece, semitones: 3).get()
        XCTAssertEqual(pages, moved.pages, "the layout of the notes three semitones up")
    }

    /// The Pen and the roll's note editor on the piece in another key: refused with the line why, the ink hidden; the one rule
    /// for notes that are not the written ones, the guitar's too.
    func off_testThePenAndTheNoteEditorAreRefusedInAnotherKey() {
        let score = ScoreController()
        let id = "key-view-tests-\(UUID().uuidString)"
        addTeardownBlock { UserDefaults.standard.removeObject(forKey: KeyChoice.key(id)) }
        score.keyModel.open(id)
        XCTAssertNil(score.penRefusal)
        XCTAssertFalse(score.penRefused(true))
        XCTAssertNil(score.noteEditRefusal)
        XCTAssertTrue(score.keyModel.choose(-2))
        XCTAssertEqual(score.penRefusal, "key.noPen")
        score.penModel.penOn = true
        XCTAssertTrue(score.penRefused(true))
        XCTAssertFalse(score.penModel.penOn, "the Pen goes off")
        XCTAssertEqual(score.noteEditRefusal, "key.noEdit")
        XCTAssertEqual(score.semitonesShown, -2, "Expand's card is moved as the pages are")
        XCTAssertFalse(score.penRefused(false), "turning it off is never refused")
    }

    /// «Сохранить в этой тональности» and «Сохранить для гитары»: a draft of the whole piece in the key shown, named by
    /// it, its toast's «Отменить» taking the draft away.
    func off_testSavingInTheKeyMakesADraftTheToastTakesAway() async throws {
        let example = try XCTUnwrap(KitPiece.example)
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        defer { _ = MusicCore.close(piece: piece.id) }
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).motiff.json")
        addTeardownBlock { try? FileManager.default.removeItem(at: file) }
        let sources = SourcesController()
        await sources.load(piece: piece.id, file: file)
        let made = await sources.saveInKey(3)
        let draft = try XCTUnwrap(made, "\(sources.status ?? "")")
        XCTAssertEqual(sources.layers.draft(draft)?.name, "In C minor")
        XCTAssertEqual(sources.toast?.undo, .draftMade(draft))
        await sources.undo()
        XCTAssertNil(sources.layers.draft(draft), "«Отменить» takes the draft away")
        XCTAssertNil(sources.toast)

        // «Сохранить для гитары» the same way (the 1.10 lead's decision 1), its draft keeping the key shown.
        let savedForGuitar = await sources.saveForGuitar(GuitarPlay(level: .melody, capo: nil, strategy: .comfortable), semitones: 3)
        let guitar = try XCTUnwrap(savedForGuitar, "\(sources.status ?? "")")
        XCTAssertEqual(sources.layers.draft(guitar)?.name.hasSuffix("in C minor"), true, "named with the key")
        XCTAssertEqual(sources.toast?.undo, .draftMade(guitar))
        await sources.undo()
        XCTAssertNil(sources.layers.draft(guitar))
    }
}
