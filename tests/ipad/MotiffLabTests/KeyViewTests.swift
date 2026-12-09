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
    func testTheKeyIsKeptPerPieceAndNotOfferedOnADraftsView() {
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
    func testTheStepsStopAtAnOctaveAndTheBadgeSaysTheMove() {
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

    /// The shelf's «Тональность» in words (v1.13 plan item 1, E-key-18): as written its name, «Тональность» before it is read
    /// and where the piece states no key; moved «ля минор → си минор», the move in the name's place while it is read, where
    /// the piece states no key and at an octave; short, the key shown alone; in «⋯», named whole.
    func testTheShelfsKeySaysTheKeyAndTheMove() {
        let ru = UIText(language: "ru")
        let say = { (original: String?, shown: String?, semitones: Int, form: KeyWords) in
            KeyWords.say(original: original, shown: shown, semitones: semitones, ru, form)
        }
        XCTAssertEqual(say("ля минор", "ля минор", 0, .shelf), "Тональность: ля минор")
        XCTAssertEqual(say("ля минор", "ля минор", 0, .short), "ля минор")
        XCTAssertEqual(say(nil, nil, 0, .shelf), "Тональность", "before it is read, or no key stated")
        XCTAssertEqual(say(nil, nil, 0, .short), "Тональность")
        XCTAssertEqual(say("ля минор", "си минор", 2, .shelf), "ля минор → си минор")
        XCTAssertEqual(say("ля минор", "си минор", 2, .short), "си минор")
        XCTAssertEqual(say("ля минор", "си минор", 2, .menu), "Тональность: ля минор → си минор")
        XCTAssertEqual(say("ля минор", nil, 2, .shelf), "ля минор → +2", "while the key shown is read")
        XCTAssertEqual(say("ля минор", "ля минор", 12, .shelf), "ля минор → +12", "an octave: the move, not the same name")
        XCTAssertEqual(say("ля минор", "ля минор", -12, .short), "\u{2212}12")
        XCTAssertEqual(say(nil, nil, 3, .shelf), "Тональность: +3", "no key stated, or the PDF, where nothing is read")
        XCTAssertEqual(say(nil, nil, 3, .menu), "Тональность: +3")
        XCTAssertEqual(say(nil, nil, 3, .short), "+3")

        let model = KeyViewModel(defaults: defaults)
        model.open("p1")
        XCTAssertEqual(model.spoken(ru), "Тональность")
        XCTAssertTrue(model.choose(3))
        XCTAssertEqual(model.spoken(ru), "Тональность перенесена на +3", "nothing read: the move")
        XCTAssertEqual(model.widest(ru, .shelf), ["Тональность", "Тональность: \u{2212}12", "Тональность: +12"])
    }

    /// Every call that shows or plays the Notes carries the key shown, and none does as written, so those requests are as
    /// before 1.10.
    func testTheRequestsCarryTheSemitones() throws {
        XCTAssertEqual(Player.notesRequest(hands: .right, guitar: nil, voices: .all, semitones: 0), Player.handsRequest(.right))
        XCTAssertNil(Player.notesRequest(hands: .both, guitar: nil, voices: .all, semitones: 0))
        let both = try fields(Player.notesRequest(hands: .both, guitar: nil, voices: .all, semitones: 3))
        XCTAssertEqual(both["semitones"] as? Int, 3)
        XCTAssertNil(both["hands"])
        let left = try fields(Player.notesRequest(hands: .left, guitar: nil, voices: .all, semitones: -2))
        XCTAssertEqual(left["hands"] as? String, "left")
        XCTAssertEqual(left["semitones"] as? Int, -2)
        let guitar = try fields(Player.notesRequest(hands: .both, guitar: GuitarPlay(level: .melody, capo: nil, strategy: .comfortable), voices: .all, semitones: 5))
        XCTAssertEqual(guitar["of"] as? String, "guitar")
        XCTAssertEqual(guitar["semitones"] as? Int, 5)

        let model = GuitarViewModel(defaults: defaults)
        model.open("p1")
        XCTAssertTrue(model.choose { $0.instrument = .guitar })
        XCTAssertEqual(try fields(model.request(title: "T", semitones: 3))["semitones"] as? Int, 3, "guitar.view")
        XCTAssertNil(try fields(model.request(title: "T"))["semitones"])
        XCTAssertEqual(KeyChoice.fields(["title": "T"], moved: 0).count, 1)
    }

    /// notation's "key" decodes into what «Тональность» shows: the names, the line and the circle by fifths.
    func testTheKeyAnswerDecodes() throws {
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

    /// A real piece: the row reads its key for the key shown, newer choices first; Insights says its facts are the written
    /// key's while moved; the pages, the guitar version and what sounds come in the key shown.
    func testARealPieceIsReadAndShownInTheKeyChosen() async throws {
        let example = try XCTUnwrap(KitPiece.example)
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        defer { _ = MusicCore.close(piece: piece.id) }
        let model = KeyViewModel(defaults: defaults)
        model.open("elise")
        await model.read(on: piece.id)
        XCTAssertEqual(model.answer?.original?.name, "A minor")
        XCTAssertEqual(model.shownName, "A minor")
        let en = UIText(language: "en")
        XCTAssertEqual(model.words(en), "Key: A minor", "the shelf's key as written (v1.13)")
        XCTAssertEqual(model.spoken(en), "Key: A minor")
        XCTAssertEqual(model.circle?.sectors.count, 12, "the circle drawn as the Reference's, with its short labels")
        XCTAssertNil(model.factsNote(UIText(language: "en")), "as written, no line")
        XCTAssertTrue(model.choose(3))
        XCTAssertNil(model.shownName, "the answer read is the other key's")
        XCTAssertEqual(model.words(en), "A minor → +3", "the move stands for the key shown while it is read")
        await model.read(on: piece.id)
        XCTAssertEqual(model.shownName, "C minor")
        XCTAssertEqual(model.words(en), "A minor → C minor", "the shelf's key moved, plum (v1.13)")
        XCTAssertEqual(model.words(en, .short), "C minor")
        XCTAssertEqual(model.words(en, .menu), "Key: A minor → C minor")
        XCTAssertEqual(model.spoken(en), "Key: C minor, moved by +3. As written: A minor")
        // E-key-18: the widest words of every key of the circle are held, so a key chosen never changes the shelf's size.
        let widest = model.widest(en, .shelf)
        XCTAssertTrue(widest.contains("Key: A minor") && widest.contains("A minor → C minor") && widest.contains("A minor → −12"))
        XCTAssertEqual(Set(widest).count, widest.count, "each once")
        XCTAssertEqual(model.factsNote(UIText(language: "en")), "Facts are in the original key (A minor)")

        let moved = try Engraver.engrave(piece: piece.id, title: example.title, semitones: 3).get()
        let written = try Engraver.engrave(piece: piece.id, title: example.title).get()
        XCTAssertNotEqual(moved.pages, written.pages, "the pages are the notes moved")
        let sounds = try XCTUnwrap(PlaybackScore.read(MusicCore.call(piece: piece.id, "playback", Player.notesRequest(hands: .both, guitar: nil, voices: .all, semitones: 3))))
        let asWritten = try XCTUnwrap(PlaybackScore.read(MusicCore.call(piece: piece.id, "playback", nil)))
        XCTAssertEqual(sounds.notes.map(\.pitch), asWritten.notes.map { $0.pitch + 3 }, "the same notes, three semitones up")
    }

    /// Concert mode follows the key chosen (spec «Другая тональность» 3, E-key-15): the render it draws, the page told
    /// concert mode, is of the notes moved (C minor's flats in every key signature), the key shown's layout, never the
    /// written pages.
    func testConcertModeShowsThePagesInTheKeyChosen() async throws {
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

    /// A piece's recording plays as recorded (spec «Другая тональность» 4, E-key-14): a key chosen moves what the player
    /// and the roll sound and show (the Notes, heard ones too: KeyFacadeTests), never the recording's own sound, which goes
    /// on as it was.
    func testTheRecordingPlaysAsRecordedInAnotherKey() throws {
        let workspace = ScoreWorkspace(piece: OpenPiece(id: 7, title: "Nocturne", pages: [], timemap: ""))
        let listening = RecordingListening()
        workspace.sources.listening = listening
        let sound = try silence()
        listening.load(sound)
        listening.toggle(sound)
        defer { listening.stop() }
        XCTAssertTrue(listening.playing)

        workspace.keyShown(3)
        XCTAssertEqual(workspace.player.semitones, 3, "the Notes sound moved")
        XCTAssertEqual(workspace.roll.semitones, 3, "and show moved on the roll")
        XCTAssertTrue(listening.playing, "the recording goes on")
        XCTAssertEqual(listening.speed, 1, "as recorded")
    }

    /// Another key shown is another view of the notes: what was closed opens (v1.18, E-closed-12).
    func testAnotherKeyOpensClosedNotes() {
        let workspace = ScoreWorkspace(piece: OpenPiece(id: 7, title: "Nocturne", pages: [], timemap: ""))
        workspace.closedNotes.close(ScoreSelection(onset: 0, end: 1920, firstBar: 1, lastBar: 1, noteIds: ["n1"]), hands: .both)
        workspace.keyShown(3)
        XCTAssertNil(workspace.closedNotes.span)
    }

    /// «ДНК» describes the piece as written while the notes show in another key (spec «Другая тональность» 4, E-key-16): the
    /// map is asked as the app asks it, with no semitones, so its key is the written one, and it says so in Insights' line.
    func testDnaKeepsTheWrittenKeyAndSaysSoWhileMoved() async throws {
        let example = try XCTUnwrap(KitPiece.example)
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        defer { _ = MusicCore.close(piece: piece.id) }
        let model = KeyViewModel(defaults: defaults)
        model.open("elise")
        XCTAssertTrue(model.choose(3))
        await model.read(on: piece.id)
        XCTAssertEqual(model.shownName, "C minor")

        XCTAssertNil(facadeObject(DnaMap.request)?["semitones"], "the map is never asked moved")
        let id = piece.id
        let answer = await MusicCore.run { PieceCore(piece: id).send(.dna, DnaMap.request) }
        let map = try XCTUnwrap(DnaMap(answer: answer))
        XCTAssertEqual(map.keys.first?.label, "A minor", "the written key")
        let note = model.factsNote(UIText(language: "en"))
        XCTAssertEqual(note, "Facts are in the original key (A minor)")
        let screen = DnaScreen(
            map: map, title: example.title, player: Player(), text: UIText(language: "en"), close: {},
            showInScore: { _, _ in }, addBookmarks: { nil }, ask: {}, keyNote: note, playNow: { _, _, _ in },
            slowly: { _ in }, guitar: false
        )
        XCTAssertEqual(screen.keyNote, note, "the map says its facts are the written key's")
    }

    /// The Reference over the piece while moved (the 1.10 lead's decision, E-key-17): it names the written key, as asked
    /// with no semitones, and says so in Insights' line; from the library it has none.
    func testTheReferenceNamesTheWrittenKeyAndSaysSoWhileMoved() async throws {
        let example = try XCTUnwrap(KitPiece.example)
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        defer { _ = MusicCore.close(piece: piece.id) }
        let model = KeyViewModel(defaults: defaults)
        model.open("elise")
        XCTAssertTrue(model.choose(3))
        await model.read(on: piece.id)

        let reference = ReferenceController(piece: piece.id)
        await reference.load(language: "en", naming: "letters")
        XCTAssertEqual(reference.answer?.pieceKey?.name, "A minor", "the written key")
        let note = model.factsNote(UIText(language: "en"))
        XCTAssertEqual(note, "Facts are in the original key (A minor)")
        XCTAssertEqual(ReferenceSheet(text: UIText(language: "en"), settings: DeviceSettings.shared, piece: piece.id, keyNote: note).keyNote, note)
        XCTAssertNil(ReferenceSheet(text: UIText(language: "en"), settings: DeviceSettings.shared).keyNote, "from the library, no line")
    }

    /// The Pen and the roll's note editor on the piece in another key: refused with the line why, the ink hidden; the one rule
    /// for notes that are not the written ones, the guitar's too.
    func testThePenAndTheNoteEditorAreRefusedInAnotherKey() {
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
        XCTAssertEqual(score.notice?.key, "key.noPen")
        XCTAssertEqual(score.noteEditRefusal, "key.noEdit")
        XCTAssertEqual(score.semitonesShown, -2, "Expand's card is moved as the pages are")
        XCTAssertFalse(score.penRefused(false), "turning it off is never refused")
    }

    /// «Сохранить в этой тональности» and «Сохранить для гитары»: a draft of the whole piece in the key shown, named by
    /// it, its toast's «Отменить» taking the draft away.
    func testSavingInTheKeyMakesADraftTheToastTakesAway() async throws {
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
