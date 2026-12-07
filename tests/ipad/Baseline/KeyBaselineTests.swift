import XCTest

@testable import MotiffLab

/// «Другая тональность» of 1.10 (docs/ux-baseline.md, KEY-01 to KEY-06; the spec «Другая тональность», the plan of 1.10's
/// item 4 and the lead's decisions 1 to 6; docs/ui-edge-cases.md E-key-1 to E-key-13): the row «Тональность» in
/// «Инструмент», the plum badge with the move, the PDF's way to the Notes, Insights' line, the Pen and the note editor
/// refused in another key, and «Сохранить в этой тональности» with its toast. Taken through the key's model, the score's
/// controller and the Sources sheet's controller over the real music-core and the kit's piece (Für Elise) opened in
/// Russian. What the menu, the badge and the circle draw is the device's.
@MainActor
final class KeyBaselineTests: XCTestCase {
    private var opened: [Int32] = []
    private let russian = UIText(language: "ru")

    /// A device of its own for each test, emptied after it.
    private lazy var defaults: UserDefaults = {
        let name = "KeyBaselineTests.\(UUID().uuidString)"
        let device = UserDefaults(suiteName: name) ?? .standard
        addTeardownBlock { device.removePersistentDomain(forName: name) }
        return device
    }()

    override func tearDown() async throws {
        for piece in opened { MusicCore.close(piece: piece) }
        opened = []
    }

    /// The kit's piece opened in Russian, closed after the test.
    private func elise() async throws -> (piece: OpenPiece, title: String) {
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "ru", title: example.title).get()
        opened.append(piece.id)
        return (piece, example.title)
    }

    /// KEY-01: «Тональность» reads the key shown by name, how the piece is written and the circle of the twelve keys of its
    /// mode, each with the semitones music-core gives the nearer way; «−½» and «+½» stop at an octave, «Как написано» goes
    /// back; the choice is the piece's, kept on this iPad, and a draft's view offers no row.
    func testKEY01TheKeyRowShowsTheKeyTheCircleAndTheStepsKeptForThePiece() async throws {
        let (piece, _) = try await elise()
        let model = KeyViewModel(defaults: defaults)
        model.open("elise")
        XCTAssertTrue(model.offered, "on the piece's own notes")
        await model.read(on: piece.id)
        let answer = try XCTUnwrap(model.answer)
        XCTAssertEqual(answer.original?.name, "ля минор")
        XCTAssertEqual(answer.written, "Пьеса написана в ля миноре")
        XCTAssertEqual(model.shownName, "ля минор", "as written")
        XCTAssertEqual(answer.circle.count, 12, "the twelve keys of the original's mode")
        XCTAssertEqual(answer.circle.map(\.position).sorted(), Array(0..<12), "one key in each place of the circle")
        XCTAssertEqual(model.circle?.sectors.count, 12, "drawn as the Reference's circle")
        let cMinor = try XCTUnwrap(answer.circle.first { $0.name == "до минор" }, "the mode never changes")
        XCTAssertEqual(cMinor.semitones, 3, "the nearer way")

        XCTAssertTrue(model.choose(cMinor.semitones), "a tap on «до минор»")
        await model.read(on: piece.id)
        XCTAssertEqual(model.shownName, "до минор")
        XCTAssertEqual(KeyChoice.saved("elise", in: defaults).semitones, 3, "kept for the piece on this iPad")
        XCTAssertEqual(KeyChoice.saved("other", in: defaults), KeyChoice(), "another piece has its own")
        let tomorrow = KeyViewModel(defaults: defaults)
        tomorrow.open("elise")
        XCTAssertEqual(tomorrow.shown, 3, "opened again, the same key")

        XCTAssertTrue(model.choose(20))
        XCTAssertEqual(model.shown, KeyChoice.farthest, "«+½» stops at an octave")
        XCTAssertEqual(KeyChoice(semitones: 12).stepped(by: 1).semitones, 12)
        XCTAssertEqual(KeyChoice(semitones: -12).stepped(by: -1).semitones, -12, "«−½» too")
        XCTAssertTrue(model.choose(0), "«Как написано»")
        XCTAssertFalse(model.moved)
        XCTAssertFalse(model.choose(0), "as written already: nothing changes")

        model.open(nil)
        XCTAssertFalse(model.offered, "a draft's view keeps its own key: no «Тональность»")
        XCTAssertEqual(model.shown, 0)

        XCTAssertEqual(russian["key.title"], "Тональность")
        XCTAssertEqual(russian["key.down"], "−½")
        XCTAssertEqual(russian["key.up"], "+½")
        XCTAssertEqual(russian["key.asWritten"], "Как написано")
        XCTAssertEqual(russian["key.viewOnly"], "Пьеса не меняется: это вид нот, звук и ролл в другой тональности.")
    }

    /// KEY-02: the move with a true minus sign, none as written, and VoiceOver says it on the shelf's «Тональность» (v1.13);
    /// the pages, what sounds and the guitar version come moved, the same notes three semitones up.
    func testKEY02TheBadgeSaysTheMoveAndTheNotesSoundAndShowMoved() async throws {
        XCTAssertEqual(KeyChoice.badge(3), "+3")
        XCTAssertEqual(KeyChoice.badge(-2), "\u{2212}2")
        XCTAssertNil(KeyChoice.badge(0), "no badge as written")
        XCTAssertEqual(russian.format("key.movedLabel", "до минор", "+3", "ля минор"), "Тональность: до минор, перенесена на +3. Как написано: ля минор")

        let (piece, title) = try await elise()
        let moved = try Engraver.engrave(piece: piece.id, title: title, semitones: 3).get()
        let written = try Engraver.engrave(piece: piece.id, title: title).get()
        XCTAssertNotEqual(moved.pages, written.pages, "the pages are the notes moved")
        let sounds = try XCTUnwrap(PlaybackScore.read(MusicCore.call(piece: piece.id, "playback", Player.notesRequest(hands: .both, guitar: nil, voices: .all, semitones: 3))))
        let asWritten = try XCTUnwrap(PlaybackScore.read(MusicCore.call(piece: piece.id, "playback", nil)))
        XCTAssertEqual(sounds.notes.map(\.pitch), asWritten.notes.map { $0.pitch + 3 }, "the same notes, three semitones up")

        let guitar = GuitarViewModel(defaults: defaults)
        guitar.open("elise")
        XCTAssertTrue(guitar.choose { $0.instrument = .guitar })
        let request = try XCTUnwrap(facadeObject(try XCTUnwrap(guitar.request(title: title, semitones: 3))))
        XCTAssertEqual(request["semitones"] as? Int, 3, "the guitar version is worked out in the key shown")
    }

    /// KEY-03: on the PDF «Инструмент» is offered for the piece's Notes by their project id; a key chosen there is kept for
    /// those Notes, which open in it; nothing is read on the PDF, so no circle; a PDF linked in a folder offers nothing.
    func testKEY03OnThePdfAKeyChosenIsKeptForTheNotesWhichOpenInIt() throws {
        let file = URL(fileURLWithPath: "/shelf/Silent Ocean.motiff.json")
        let own = try XCTUnwrap(PieceSummary(answer: #"{"project": {"id": "p_1", "hasNotes": true, "document": true}}"#))
        let other = try XCTUnwrap(OtherView.of(file, own: own, in: [:]), "the PDF of a piece with notes offers its notes")
        XCTAssertEqual(other.project, "p_1")

        let onPdf = KeyViewModel(defaults: defaults)
        onPdf.open(other.project)
        XCTAssertTrue(onPdf.offered, "«Инструмент» on the PDF")
        XCTAssertTrue(onPdf.choose(3), "chosen: the PDF bar opens the Notes")
        XCTAssertNil(onPdf.answer, "nothing read on the PDF: the steps, no circle")
        let notes = KeyViewModel(defaults: defaults)
        notes.open("p_1")
        XCTAssertEqual(notes.shown, 3, "the Notes open in the key chosen")

        let pdfOnly = try XCTUnwrap(PieceSummary(answer: #"{"project": {"id": "p_2", "hasNotes": false, "document": true}}"#))
        XCTAssertNil(OtherView.of(file, own: pdfOnly, in: [:]), "no Notes: no button")
    }

    /// KEY-04: while moved, Insights opens with the line that its facts are the written key's; none as written.
    func testKEY04InsightsSaysItsFactsAreInTheOriginalKey() async throws {
        let (piece, _) = try await elise()
        let model = KeyViewModel(defaults: defaults)
        model.open("elise")
        await model.read(on: piece.id)
        XCTAssertNil(model.factsNote(russian), "as written, no line")
        XCTAssertTrue(model.choose(3))
        await model.read(on: piece.id)
        XCTAssertEqual(model.factsNote(russian), "Факты — в оригинальной тональности (ля минор)")
        XCTAssertEqual(russian["key.factsOriginalNoKey"], "Факты — в оригинальной тональности")
        XCTAssertTrue(model.choose(0))
        XCTAssertNil(model.factsNote(russian))
    }

    /// KEY-05: in another key the Pen is refused and goes off with the line why, the ink hidden; the roll's note editor is
    /// refused with its line; both come back with «Как написано»; turning the Pen off is never refused.
    func testKEY05ThePenAndTheNoteEditorAreRefusedInAnotherKeyWithTheLineWhy() {
        let score = ScoreController()
        let id = "key-baseline-\(UUID().uuidString)"
        addTeardownBlock { UserDefaults.standard.removeObject(forKey: KeyChoice.key(id)) }
        score.keyModel.open(id)
        XCTAssertNil(score.penRefusal, "as written the Pen writes")
        XCTAssertNil(score.noteEditRefusal)
        XCTAssertTrue(score.keyModel.choose(3))
        score.penModel.penOn = true
        XCTAssertTrue(score.penRefused(true))
        XCTAssertFalse(score.penModel.penOn, "the Pen goes off")
        XCTAssertEqual(score.notice?.key, "key.noPen")
        XCTAssertFalse(score.penRefused(false), "turning it off is never refused")
        XCTAssertEqual(score.noteEditRefusal, "key.noEdit")
        XCTAssertEqual(russian["key.noPen"], "Пометки пером — в оригинальной тональности или в сохранённом черновике.")
        XCTAssertEqual(russian["key.noEdit"], "Ноты правятся в оригинальной тональности: верните «Как написано».")
        XCTAssertEqual(russian["key.whileEditing"], "Сначала сохраните или отмените правку нот.")
        XCTAssertTrue(score.keyModel.choose(0), "«Как написано»")
        XCTAssertNil(score.penRefusal)
        XCTAssertNil(score.noteEditRefusal)
    }

    /// KEY-06: «Сохранить в этой тональности» makes a draft of the whole piece in the key shown, named by it, with the toast
    /// «Создан черновик «…»» whose «Отменить» takes the draft away; «Сохранить для гитары» on a moved view keeps the move in
    /// the guitar draft's name.
    func testKEY06SavingInThisKeyMakesADraftNamedByTheKeyWithItsToast() async throws {
        let (piece, _) = try await elise()
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).motiff.json")
        addTeardownBlock { try? FileManager.default.removeItem(at: file) }
        let sources = SourcesController()
        await sources.load(piece: piece.id, file: file)
        let made = await sources.saveInKey(3)
        let draft = try XCTUnwrap(made, "\(sources.status ?? "")")
        XCTAssertEqual(sources.layers.draft(draft)?.name, "В до миноре")
        XCTAssertEqual(sources.toast?.undo, .draftMade(draft))
        XCTAssertEqual(russian.format("drafts.toastMade", "В до миноре"), "Создан черновик «В до миноре»")
        XCTAssertEqual(russian["key.save"], "Сохранить в этой тональности")
        await sources.undo()
        XCTAssertNil(sources.layers.draft(draft), "«Отменить» takes the draft away")
        XCTAssertNil(sources.toast)

        let savedForGuitar = await sources.saveForGuitar(GuitarPlay(level: .melody, capo: nil, strategy: .comfortable), semitones: 3)
        let guitar = try XCTUnwrap(savedForGuitar, "\(sources.status ?? "")")
        XCTAssertEqual(sources.layers.draft(guitar)?.name.hasSuffix("в до миноре"), true, "the guitar draft keeps the move")
        XCTAssertEqual(sources.toast?.undo, .draftMade(guitar), "the same toast")
    }
}
