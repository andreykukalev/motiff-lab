import XCTest

@testable import MotiffLab

/// What the guitar's baseline tests share (GuitarBaselineTests GTR-01 to GTR-14, GuitarDraftBaselineTests GTR-15 to GTR-19):
/// Für Elise opened in Russian, the guitar view's model kept in a suite of settings of their own, a version shown as a
/// render shows it, the piece in its Sources; what a test opened or left on the device goes in `tearDown`. No tests.
@MainActor
class GuitarBaselineCase: XCTestCase {
    /// The device's settings the choices are kept in, a suite of these tests' own.
    let defaults = UserDefaults(suiteName: "GuitarBaselineTests")!
    var pieces: [Int32] = []
    /// What a test left on the device: the project files.
    var leftovers: [URL] = []
    let russian = UIText(language: "ru")
    let english = UIText(language: "en")
    let pages = ShownPages(pages: [], timemap: "[]", screen: false, changed: false)

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: "GuitarBaselineTests")
        for piece in pieces { _ = MusicCore.close(piece: piece) }
        pieces = []
        for url in leftovers { try? FileManager.default.removeItem(at: url) }
        leftovers = []
    }

    /// Für Elise opened as the library opens it, in Russian.
    func elise() async throws -> OpenPiece {
        let example = try XCTUnwrap(OpenPiece.example, "Für Elise is in the app")
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "ru", title: example.title).get()
        pieces.append(piece.id)
        return piece
    }

    /// The guitar view's model for the piece's own notes (its project id "elise"), the account's plan as `pro`.
    func guitar(pro: Bool = false) -> GuitarViewModel {
        let model = GuitarViewModel(defaults: defaults)
        model.open("elise")
        model.allow(pro: pro)
        return model
    }

    /// The guitar version music-core works out for what `model` asks of `piece` (`guitar.view`, as a render asks it),
    /// shown as a render shows it: its «Гриф» made, its facts told.
    @discardableResult
    func show(_ model: GuitarViewModel, of piece: OpenPiece) async throws -> GuitarViewAnswer {
        let request = try XCTUnwrap(model.request(title: piece.title), "the guitar is on")
        let asked = await PieceCore(piece: piece.id).guitarView(request)
        let answer = try XCTUnwrap(asked.value, asked.text)
        _ = model.showing(pages, answer: answer, request: request)
        return answer
    }

    /// The piece opened with its Sources, saved to a project file of its own.
    func inSources() async throws -> (piece: OpenPiece, sources: SourcesController, file: URL) {
        let piece = try await elise()
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("gtr-baseline-\(UUID().uuidString).motiff.json")
        leftovers.append(file)
        let sources = SourcesController()
        await sources.load(piece: piece.id, file: file)
        return (piece, sources, file)
    }

    /// A guitar draft's notes as its view reads them (`drafts.guitar`).
    func draftNotes(_ draft: String, of piece: OpenPiece) async throws -> [GuitarViewAnswer.Note] {
        let asked = await PieceCore(piece: piece.id).draftGuitar(facadeRequest(["draft": draft, "display": "tab"]))
        return try XCTUnwrap(asked.value, asked.text).notes
    }
}

/// The guitar view of 1.9 «Гитара» (docs/ux-baseline.md, GTR-01 to GTR-14; the UX «Гитара в приложении», Andrei's «Да,
/// все рекомендации» of 2026-12-02 21:41 UTC to 1а, 2б and 3а and «Да, всё; сталь» of 22:37 UTC; decision record 0038;
/// the lead's decisions in docs/ui-edge-cases.md E-guitar-1 to E-guitar-25): «Инструмент» and the choice kept for the
/// piece, the guitar version's page, «Голоса», no pen, the Pro part, the guitar's sound, «Гриф», Insights «Гитара» and its
/// trials, the cards at a tablature's note and at a chord name (the guitar draft: GuitarDraftBaselineTests.swift). Für
/// Elise as the app bundles it, opened in Russian, its guitar versions as music-core works them out, taken through the
/// guitar view's model and the score's workspace; the popover's, the drawer's, the cards' and the page's look are the
/// device's.
@MainActor
final class GuitarBaselineTests: GuitarBaselineCase {
    /// GTR-01: «Инструмент» chooses the piano or the guitar, and for the guitar what to play, the capo, the notation and the
    /// fingering; the choice is kept for the piece on this iPad (the piece opens on it again, another piece has its own, a
    /// view shown over the piece offers none) and the guitar version is laid out as the piano's notes are, its tablature's
    /// notes named by the piece's.
    func testGTR01TheInstrumentIsChosenForThePieceOnThisIPadAndItsGuitarVersionShows() async throws {
        let piece = try await elise()
        let model = guitar()
        XCTAssertTrue(model.offered)
        XCTAssertFalse(model.allowed.guitar, "a piece opens on the piano")
        XCTAssertNil(model.request(title: piece.title), "the piano asks nothing of guitar.view")
        XCTAssertTrue(model.choose { $0.instrument = .guitar })
        XCTAssertEqual(GuitarChoice.saved("elise", in: defaults).instrument, .guitar, "kept for the piece on this iPad")
        XCTAssertEqual(GuitarChoice.saved("another", in: defaults), GuitarChoice(), "another piece has its own")

        let request = try XCTUnwrap(model.request(title: piece.title))
        let fields = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(request.utf8)) as? [String: Any])
        XCTAssertEqual(fields["level"] as? String, "melody")
        XCTAssertEqual(fields["capo"] as? String, "auto")
        XCTAssertEqual(fields["display"] as? String, "both", "the notes over the tablature")
        XCTAssertEqual(fields["strategy"] as? String, "comfortable")
        let (answer, engraving) = try await model.engraving(request, options: Engraver.a4(evenBars: false), of: piece.id, text: russian).get()
        XCTAssertFalse(answer.notes.isEmpty)
        XCTAssertFalse(engraving.pages.isEmpty)
        XCTAssertTrue(engraving.pages[0].contains("tab-"), "the tablature under the staff, its notes the piece's")

        XCTAssertTrue(model.choose { $0.display = .tab }, "the notation is free")
        let again = GuitarViewModel(defaults: defaults)
        again.open("elise")
        XCTAssertEqual(again.choice, model.choice, "the piece opens on the instrument it was left on")
        again.open(nil)
        XCTAssertFalse(again.offered, "a view shown over the piece offers no «Инструмент»")

        XCTAssertEqual([russian["guitar.instrument"], russian["guitar.instrument.piano"], russian["guitar.instrument.guitar"]], ["Инструмент", "Фортепиано", "Гитара"])
        XCTAssertEqual(GuitarChoice.Level.allCases.map { russian["guitar.level.\($0.rawValue)"] }, ["Мелодия", "Мелодия и бас", "Мелодия и аккорды"])
        XCTAssertEqual(GuitarChoice.Display.allCases.map { russian["guitar.display.\($0.rawValue)"] }, ["Ноты и табы", "Табы", "Ноты"])
        XCTAssertEqual(GuitarChoice.Strategy.allCases.map { russian["guitar.strategy.\($0.rawValue)"] }, ["Удобная", "Ниже по грифу"])
        XCTAssertEqual(GuitarChoice.maxCapo, 7, "«Авто», «Без каподастра» or a fret from 1 to 7")
        XCTAssertEqual(russian["guitar.viewOnly"], "Пьеса не меняется: это вид нот. Звучит гитара.")
    }

    /// GTR-02: the chord names over the staff are the engine's, never the notes' (inferred, in italic, drawn grey), the
    /// legend before the first page names the shapes with «Аккорды найдены по нотам», the chords the engine is unsure of
    /// are told the page for their «?»; a capo with no chords is said alone, the tablature's frets counting from it.
    func testGTR02TheChordNamesAreTheEnginesAndTheLegendSaysSo() async throws {
        let piece = try await elise()
        let model = guitar(pro: true)
        XCTAssertTrue(model.choose { $0.instrument = .guitar })
        XCTAssertTrue(model.choose { $0.level = .melodyAndChords })
        let answer = try await show(model, of: piece)
        XCTAssertFalse(answer.chords.isEmpty)
        let names = answer.mei.components(separatedBy: "<harm").dropFirst()
        XCTAssertFalse(names.isEmpty, "chord names over the staff")
        for name in names {
            XCTAssertTrue(name.prefix(while: { $0 != ">" }).contains("type=\"inferred\""), "a chord name is inferred")
            XCTAssertTrue(name.contains("fontstyle=\"italic\""), "in italic")
        }
        XCTAssertEqual(answer.capo.fret, 0, "Für Elise needs no capo")

        let told = model.page(russian)
        XCTAssertEqual(told["on"] as? Bool, true)
        XCTAssertEqual(told["chords"] as? Int, answer.chords.count)
        XCTAssertEqual(told["uncertain"] as? [Int], answer.uncertain)
        let legend = try XCTUnwrap(told["legend"] as? [String: Any])
        XCTAssertEqual(legend["caption"] as? String, "Аккорды найдены по нотам · каподастр не нужен")
        XCTAssertEqual((legend["shapes"] as? [[String: Any]])?.compactMap { $0["name"] as? String }, answer.shapes.map(\.name))

        XCTAssertTrue(model.choose { $0.level = .melody })
        XCTAssertTrue(model.choose { $0.capo = 3 })
        let capoed = try await show(model, of: piece)
        XCTAssertEqual(capoed.capo.fret, 3)
        let alone = try XCTUnwrap(model.page(russian)["legend"] as? [String: Any])
        XCTAssertEqual(alone["caption"] as? String, "Каподастр: 3 лад")
        XCTAssertEqual((alone["shapes"] as? [Any])?.count, 0)
    }

    /// GTR-03: «Голоса» in place of «Руки» at «Мелодия и бас»: all, the melody or the bass sound; at a level with one line
    /// a bass chosen plays that line.
    func testGTR03TheVoicesPlayTheMelodyOrTheBassAtMelodyAndBass() async throws {
        let piece = try await elise()
        let play = GuitarPlay(level: .melodyAndBass, capo: nil, strategy: .comfortable)
        let heard = { (voices: GuitarVoices) throws -> Int in
            let notes = PlaybackScore.read(MusicCore.call(piece: piece.id, "playback", Player.notesRequest(hands: .both, guitar: play, voices: voices)))
            return try XCTUnwrap(notes, "music-core plays the guitar version").notes.count
        }
        let all = try heard(.all)
        let melody = try heard(.melody)
        let bass = try heard(.bass)
        XCTAssertGreaterThan(melody, 0)
        XCTAssertGreaterThan(bass, 0)
        XCTAssertLessThan(melody, all)
        XCTAssertLessThan(bass, all)
        let request = try XCTUnwrap(Player.notesRequest(hands: .right, guitar: play, voices: .bass))
        let fields = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(request.utf8)) as? [String: Any])
        XCTAssertEqual(fields["voice"] as? String, "bass")
        XCTAssertNil(fields["hands"], "the voices, not the hands")
        XCTAssertEqual(GuitarVoices.bass.heard(at: .melody), .all, "one line plays whatever was chosen")
        XCTAssertEqual(GuitarVoices.bass.heard(at: .melodyAndChords), .all)
        XCTAssertEqual(russian.format("pill.voicesLabel", russian[GuitarVoices.bass.labelKey]), "Голоса: бас")
        XCTAssertEqual(GuitarVoices.allCases.map { russian[$0.labelKey] }, ["все", "мелодия", "бас"])
    }

    /// GTR-04: on the guitar's notes the Pen goes off with a word why, and is refused there again; the selection's actions
    /// offer no «Заметка» (its marker is the piano's notes'); Bookmark, Insights and More stay.
    func testGTR04NoPenAndNoNoteOnTheGuitarsNotes() async throws {
        let piece = try await elise()
        let workspace = ScoreWorkspace(piece: OpenPiece(id: piece.id, title: piece.title, pages: [], timemap: ""))
        let score = workspace.score
        score.penModel.penOn = true
        XCTAssertTrue(score.penModel.penOn, "the piano's notes take the pen")
        score.chooseGuitar { $0.instrument = .guitar }
        XCTAssertFalse(score.penModel.penOn, "choosing the guitar turns the pen off")
        try await show(score.guitar, of: piece)
        score.penModel.penOn = true
        XCTAssertFalse(score.penModel.penOn, "refused on the guitar's notes")
        XCTAssertEqual(score.notice?.key, "guitar.noPen")
        XCTAssertEqual(russian["guitar.noPen"], "В гитарном виде пера нет: пометки сделаны на нотах фортепиано.")
        XCTAssertEqual(SelectionActions.offered(viewOnly: false, notes: true, guitar: true), [.bookmark, .insights, .more])
        XCTAssertTrue(SelectionActions.offered(viewOnly: false, notes: true, guitar: false).contains(.note), "the piano's notes keep it")
    }

    /// GTR-05 (2б): «Мелодия» with the tablature, the sound and the notation is free; the other levels, a capo set by hand
    /// and «Ниже по грифу» are Pro: tapped without it, not applied, and the menu says why (signed out: that an account is
    /// needed); «Сохранить для гитары» without it says so too. A Pro choice made with Pro is kept when Pro goes (the free
    /// view shows) and shows again when the plan allows it.
    func testGTR05TheMelodyIsFreeTheRestProAndAProChoiceIsKept() {
        let model = guitar()
        XCTAssertTrue(model.choose { $0.instrument = .guitar })
        XCTAssertTrue(model.choose { $0.display = .notes }, "the notation is free")
        let proParts: [(inout GuitarChoice) -> Void] = [{ $0.level = .melodyAndBass }, { $0.level = .melodyAndChords }, { $0.capo = 2 }, { $0.capo = 0 }, { $0.strategy = .low }]
        for part in proParts {
            XCTAssertFalse(model.choose(part), "Pro without Pro")
            XCTAssertTrue(model.proAsked, "the menu says why")
            XCTAssertEqual(model.allowed, GuitarChoice(instrument: .guitar, display: .notes), "the free view stays")
        }
        model.allow(pro: true)
        XCTAssertFalse(model.proAsked)
        XCTAssertTrue(model.choose { $0.level = .melodyAndChords })
        XCTAssertTrue(model.choose { $0.capo = 2 })
        model.allow(pro: false)
        XCTAssertEqual(model.allowed.level, .melody, "Pro gone: the free view shows")
        XCTAssertNil(model.allowed.capo)
        XCTAssertTrue(model.choose { $0.display = .both })
        XCTAssertEqual(model.choice.level, .melodyAndChords, "the Pro choice kept")
        XCTAssertEqual(GuitarChoice.saved("elise", in: defaults).capo, 2)
        model.allow(pro: true)
        XCTAssertEqual(model.allowed.level, .melodyAndChords, "back with the plan")
        XCTAssertEqual(model.allowed.capo, 2)

        let free = guitar()
        free.refuseWithoutPro()
        XCTAssertTrue(free.proAsked, "«Сохранить для гитары» without Pro says why")
        XCTAssertEqual(russian["guitar.proPrompt"], "«Мелодия и бас», «Мелодия и аккорды», каподастр, «Ниже по грифу» и «Сохранить для гитары» входят в Pro. «Мелодия» с табами и звуком гитары бесплатна.")
        XCTAssertEqual(russian["guitar.signInPrompt"], "«Мелодия и бас», «Мелодия и аккорды», каподастр, «Ниже по грифу» и «Сохранить для гитары» входят в Pro, нужна учётная запись. «Мелодия» с табами и звуком гитары бесплатна.")
    }

    /// GTR-06: the guitar version sounds as music-core plays it with the steel-string guitar's samples, the piano's notes
    /// with the piano; what sounds is the version on the page.
    func testGTR06TheGuitarVersionSoundsAsASteelStringGuitar() async throws {
        let piece = try await elise()
        let model = guitar()
        XCTAssertNil(model.sounding, "the piano's notes sound with the piano")
        XCTAssertTrue(model.choose { $0.instrument = .guitar })
        try await show(model, of: piece)
        let play = try XCTUnwrap(model.sounding, "the version on the page sounds")
        XCTAssertEqual(play, GuitarPlay(level: .melody, capo: nil, strategy: .comfortable))

        let workspace = ScoreWorkspace(piece: OpenPiece(id: piece.id, title: piece.title, pages: [], timemap: ""))
        XCTAssertEqual(workspace.player.instrument, .piano)
        workspace.guitarSounds(play)
        XCTAssertEqual(workspace.player.instrument, .guitar)
        XCTAssertEqual(workspace.player.guitar, play)
        workspace.guitarSounds(nil)
        XCTAssertEqual(workspace.player.instrument, .piano)
        XCTAssertNil(workspace.player.guitar)

        XCTAssertEqual(try Instrument.guitar.load().map(\.pitch), [40, 45, 50, 55, 59, 64, 69, 71, 76], "the steel-string guitar's samples, E2 to E5")
        let version = PlaybackScore.read(MusicCore.call(piece: piece.id, "playback", Player.notesRequest(hands: .both, guitar: play, voices: .all)))
        let whole = PlaybackScore.read(MusicCore.call(piece: piece.id, "playback", nil))
        XCTAssertLessThan(try XCTUnwrap(version).notes.count, try XCTUnwrap(whole).notes.count, "the melody, as the page shows it")
    }

    /// GTR-07: on a guitar version the drawer holds «Гриф» in place of the roll, and the notes sounding at the playhead
    /// light on their strings and frets; when nothing sounds nothing lights; a voice not heard does not light; back on the piano the
    /// roll comes back.
    func testGTR07TheDrawerHoldsTheFretboardWhereTheNotesSoundingLight() async throws {
        let piece = try await elise()
        let workspace = ScoreWorkspace(piece: OpenPiece(id: piece.id, title: piece.title, pages: [], timemap: ""))
        workspace.change(.open(.roll))
        let model = workspace.score.guitar
        model.allow(pro: true)
        XCTAssertTrue(model.choose { $0.instrument = .guitar })
        XCTAssertTrue(model.choose { $0.level = .melodyAndBass })
        let answer = try await show(model, of: piece)
        workspace.guitarShownChanged(true, dark: false)
        XCTAssertFalse(workspace.rollInDrawer, "«Гриф» in the drawer")
        XCTAssertNil(workspace.rollPlace)
        let board = try XCTUnwrap(model.fretboard)

        let bass = try XCTUnwrap(answer.notes.first { $0.voice == "bass" })
        let frame = board.at(bass.onset, selection: nil, voices: .all)
        XCTAssertTrue(frame.spots.allSatisfy(\.lit), "with no selection only what sounds shows")
        XCTAssertTrue(frame.spots.contains { $0.position == bass.position && $0.notes.contains(bass.id) })
        XCTAssertEqual(Set(frame.sounding.map(\.id)), Set(answer.notes.filter { $0.onset <= bass.onset && bass.onset < $0.end }.map(\.id)))
        XCTAssertFalse(board.at(bass.onset, selection: nil, voices: .melody).sounding.contains { $0.voice == "bass" }, "a voice not heard does not light")
        let after = try XCTUnwrap(answer.notes.map(\.end).max())
        XCTAssertEqual(board.at(after, selection: nil, voices: .all).spots, [], "after the last note nothing")
        XCTAssertEqual(board.at(after, selection: nil, voices: .all).line(russian), russian["fretboard.hint"])

        _ = model.showing(pages, answer: nil, request: nil)
        workspace.guitarShownChanged(false, dark: false)
        XCTAssertEqual(workspace.rollPlace, .drawer, "back on the piano the roll is in the drawer")
        XCTAssertEqual(russian["fretboard.heading"], "Гриф")
    }

    /// GTR-08: with a selection «Гриф» shows all its notes the version plays, each place once for all its notes, and the
    /// head counts the places; notes picked are the selection's; a note the version leaves out does not show.
    func testGTR08TheSelectionsNotesShowOnTheFretboardEachPlaceOnce() async throws {
        let piece = try await elise()
        let model = guitar()
        XCTAssertTrue(model.choose { $0.instrument = .guitar })
        let answer = try await show(model, of: piece)
        let board = try XCTUnwrap(model.fretboard)
        let notes = answer.notes.filter { $0.onset < 1680 }
        let selection = ScoreSelection(onset: 0, end: 1680, firstBar: 1, lastBar: 2, noteIds: notes.map(\.id) + ["no-such-note"])
        // At a moment nothing sounds (after the last note), so no spot is lit: a lit one names only the notes sounding.
        let after = try XCTUnwrap(answer.notes.map(\.end).max())
        let frame = board.at(after, selection: selection, voices: .all)
        XCTAssertEqual(Set(frame.spots.map(\.position)), Set(notes.map(\.position)), "every place of the selection's notes")
        XCTAssertEqual(frame.spots.count, Set(notes.map(\.position)).count, "each place once")
        XCTAssertEqual(frame.spots.flatMap(\.notes).sorted(), notes.map(\.id).sorted(), "each for all its notes; the one left out not shown")
        XCTAssertFalse(frame.spots.contains(where: \.lit), "nothing sounds after the last note")
        XCTAssertEqual(frame.place(selection: selection, russian), "такты 1–2 · \(russian.count("fretboard.positions", frame.spots.count)) · строй EADGBE, без каподастра")

        let one = try XCTUnwrap(notes.last)
        let picked = board.at(after, selection: ScoreSelection(onset: 0, end: 1680, firstBar: 1, lastBar: 2, noteIds: notes.map(\.id), picked: [one.id]), voices: .all)
        XCTAssertEqual(picked.spots, [FretboardFrame.Spot(position: one.position, lit: false, notes: [one.id])], "the notes picked")
    }

    /// GTR-09: under a capo «Гриф» draws it on its fret, and every number on the board and in its words counts from the
    /// capo, as the tablature's; at least twelve frets, the highest played and one beyond, never past the guitar's 20.
    func testGTR09TheFretboardsNumbersCountFromTheCapo() async throws {
        let piece = try await elise()
        let model = guitar(pro: true)
        XCTAssertTrue(model.choose { $0.instrument = .guitar })
        XCTAssertTrue(model.choose { $0.capo = 3 })
        let answer = try await show(model, of: piece)
        let board = try XCTUnwrap(model.fretboard)
        let first = try XCTUnwrap(answer.notes.first)
        let frame = board.at(first.onset, selection: nil, voices: .all)
        XCTAssertEqual(frame.capo, 3)
        XCTAssertEqual(frame.fromNut(first.position), first.fret + 3, "drawn from the nut, numbered from the capo")
        XCTAssertEqual(frame.place(selection: nil, russian), "строй EADGBE, каподастр на 3 ладу")
        XCTAssertTrue(frame.line(russian).contains(FretboardFrame.words(first.position, russian)), "the line counts from the capo too")
        XCTAssertEqual(FretboardFrame.words(.init(string: 2, fret: 1), russian), "2-я струна, 1 лад")
        XCTAssertEqual(FretboardFrame.words(.init(string: 1, fret: 0), russian), "1-я струна, открытая")
        XCTAssertGreaterThanOrEqual(frame.frets, Fretboard.least)
        XCTAssertGreaterThanOrEqual(frame.frets, min(20, 3 + (answer.notes.map(\.fret).max() ?? 0) + 1), "the highest played and one beyond")
        XCTAssertLessThanOrEqual(frame.frets, 20)
    }

    /// GTR-10: a tap on a lit place selects its notes in place of the selection there is (with «Вернуть»); a place not lit,
    /// a tap beside the places or the same notes again select nothing; a tap lands within a fingertip of a place.
    func testGTR10ATapOnALitPlaceSelectsItsNotes() async throws {
        let piece = try await elise()
        let model = guitar()
        XCTAssertTrue(model.choose { $0.instrument = .guitar })
        let answer = try await show(model, of: piece)
        let board = try XCTUnwrap(model.fretboard)
        let first = try XCTUnwrap(answer.notes.first)
        let later = try XCTUnwrap(answer.notes.first { $0.onset >= first.end && $0.position != first.position })
        let phrase = ScoreSelection(onset: 0, end: later.end, firstBar: 1, lastBar: 2, noteIds: [first.id, later.id])
        let frame = board.at(first.onset, selection: phrase, voices: .all)
        let lit = try XCTUnwrap(frame.spots.first { $0.lit })
        let unlit = try XCTUnwrap(frame.spots.first { !$0.lit })

        let layout = FretboardLayout(size: CGSize(width: 1000, height: 220), strings: 6, frets: frame.frets)
        let at = CGPoint(x: layout.x(frame.fromNut(lit.position)), y: layout.y(lit.position.string))
        XCTAssertEqual(layout.spot(at: at, of: frame), lit, "a tap on the place")
        XCTAssertNil(layout.spot(at: CGPoint(x: layout.size.width - 1, y: layout.size.height - 1), of: frame), "beside the places")

        let picked = try XCTUnwrap(FretboardFrame.pick(lit, selection: phrase))
        XCTAssertEqual(picked.notes, lit.notes)
        XCTAssertTrue(picked.replaces, "in place of the phrase, with «Вернуть»")
        XCTAssertFalse(try XCTUnwrap(FretboardFrame.pick(lit, selection: nil)).replaces)
        XCTAssertNil(FretboardFrame.pick(lit, selection: ScoreSelection(onset: 0, end: later.end, firstBar: 1, lastBar: 2, noteIds: lit.notes, picked: lit.notes)), "the same notes again")
        XCTAssertNil(FretboardFrame.pick(unlit, selection: phrase), "a place not lit")
        XCTAssertNil(FretboardFrame.pick(nil, selection: phrase), "beside the places")
        XCTAssertEqual(russian.format("fretboard.select", "x"), "Выделить: x")
    }

    /// GTR-11: while a guitar version shows, Insights has «Как сделана гитарная версия»: the engine's facts in music-core's
    /// words (inferred, with no evidence to open), with no selection too, and the lens «Гитара» to filter to; a fact's
    /// places ring as any fact's; back on the piano the group and the lens go.
    func testGTR11InsightsSayHowTheGuitarVersionIsMade() async throws {
        let piece = try await elise()
        let workspace = ScoreWorkspace(piece: OpenPiece(id: piece.id, title: piece.title, pages: [], timemap: ""))
        workspace.wire()
        let model = workspace.score.guitar
        XCTAssertTrue(model.choose { $0.instrument = .guitar })
        let answer = try await show(model, of: piece)
        let insights = workspace.insights
        XCTAssertFalse(answer.facts.isEmpty)
        XCTAssertNil(insights.understanding, "no selection read")
        XCTAssertEqual(insights.guitarShown.map(\.id), answer.facts.map(\.id), "shown with no selection")
        XCTAssertEqual(insights.guitar.map(\.text), answer.facts.map(\.text), "music-core's words")
        XCTAssertEqual(Set(insights.guitar.map(\.certainty)), ["inferred"])
        XCTAssertFalse(insights.guitar.contains(where: \.hasEvidence))
        XCTAssertEqual(insights.lenses, [Fact.guitarLens])
        let placed = try XCTUnwrap(insights.guitar.first { !$0.places.isEmpty }, "a fact names places")
        insights.choose(placed)
        XCTAssertEqual(insights.chosen?.places, placed.places, "its places ring")
        XCTAssertEqual(russian["insights.guitar"], "Как сделана гитарная версия")

        _ = model.showing(pages, answer: nil, request: nil)
        XCTAssertEqual(insights.guitar, [])
        XCTAssertEqual(insights.lenses, [])
    }

    /// GTR-12: Insights' trials «Без каподастра» (where a capo is used) and «Ниже по грифу» (where the fingering is
    /// «Удобная») change the version on the page as «Инструмент» would and «Как было» puts the choice back; they are Pro.
    func testGTR12TheTrialsAreProAndTakenBack() async throws {
        let piece = try await elise()
        let model = guitar()
        XCTAssertTrue(model.choose { $0.instrument = .guitar })
        let free = try await show(model, of: piece)
        XCTAssertEqual(GuitarTrial.offered(capo: free.capo.fret, model.allowed), [.lower], "no capo used: «Ниже по грифу» alone")
        XCTAssertFalse(model.tryOut(.lower))
        XCTAssertTrue(model.proAsked)
        XCTAssertNil(model.tried)

        model.allow(pro: true)
        XCTAssertTrue(model.choose { $0.capo = 2 })
        let capoed = try await show(model, of: piece)
        XCTAssertEqual(GuitarTrial.offered(capo: capoed.capo.fret, model.allowed), [.noCapo, .lower])
        XCTAssertTrue(model.tryOut(.noCapo))
        XCTAssertEqual(model.allowed.capo, 0)
        let tried = try await show(model, of: piece)
        XCTAssertEqual(tried.capo.fret, 0, "the page shows the trial")
        model.takeTrialBack()
        XCTAssertNil(model.tried)
        XCTAssertEqual(model.allowed.capo, 2, "«Как было»")
        XCTAssertEqual(GuitarChoice.saved("elise", in: defaults).capo, 2)
        XCTAssertEqual(["guitar.trial.noCapo", "guitar.trial.lower", "guitar.trial.back"].map { russian[$0] }, ["Без каподастра", "Ниже по грифу", "Как было"])
    }

    /// GTR-13: a tablature's number tapped opens the note's card at it: its line, where it is played now and the other
    /// places music-core found for it, to look at free; the piano's notes have none; the card goes with the version.
    func testGTR13ATabNoteTappedShowsWhereElseItCanBePlayed() async throws {
        let piece = try await elise()
        let model = guitar()
        XCTAssertTrue(model.choose { $0.instrument = .guitar })
        let answer = try await show(model, of: piece)
        let note = try XCTUnwrap(answer.notes.first { !$0.alternatives.isEmpty })
        XCTAssertTrue(model.pickNote(note.id, at: CGPoint(x: 10, y: 20)))
        guard case .note(let shown)? = model.card?.subject else { return XCTFail("the note's card") }
        XCTAssertEqual(shown.position, note.position)
        XCTAssertEqual(shown.alternatives, note.alternatives)
        XCTAssertEqual(model.card?.onset, note.onset, "for its bar")
        _ = model.showing(pages, answer: answer, request: "another")
        XCTAssertNil(model.card, "it goes with the version")
        _ = model.showing(pages, answer: nil, request: nil)
        XCTAssertFalse(model.pickNote(note.id, at: .zero), "the piano's notes have no tablature")
        XCTAssertEqual(["guitar.noteCard.melody", "guitar.noteCard.now", "guitar.noteCard.others", "guitar.placeHere"].map { russian[$0] }, ["Мелодия", "сейчас", "Ещё можно сыграть", "Поставить сюда"])
        XCTAssertEqual(russian["guitar.placeHere.pro"], "Ставить ноту на другую струну входит в Pro: это сохраняется в гитарный черновик. Смотреть, где ещё её можно сыграть, бесплатно.")
    }

    /// GTR-14: a chord name tapped opens its card: the shape the hand holds, drawn from the fret music-core says, read
    /// string by string, and under a capo the chord it sounds; found by the engine, said so.
    func testGTR14AChordNameTappedShowsItsShapeAndWhatItSounds() async throws {
        let piece = try await elise()
        let model = guitar(pro: true)
        XCTAssertTrue(model.choose { $0.instrument = .guitar })
        XCTAssertTrue(model.choose { $0.level = .melodyAndChords })
        let answer = try await show(model, of: piece)
        XCTAssertTrue(model.pickChord(0, at: .zero))
        guard case let .chord(chord, shape, capo)? = model.card?.subject else { return XCTFail("the chord's card") }
        XCTAssertEqual(chord, answer.chords[0])
        XCTAssertEqual(shape?.name, chord.shape)
        XCTAssertEqual(capo, 0)
        XCTAssertFalse(model.pickChord(answer.chords.count, at: .zero), "no such chord: no card")
        let am = try XCTUnwrap(answer.shapes.first { $0.name == "Am" })
        XCTAssertEqual(am.baseFret, 1)
        XCTAssertEqual(ChordDiagram.words(am.frets, english), "string 6 not played; string 5, open; string 4, fret 2; string 3, fret 2; string 2, fret 1; string 1, open")

        XCTAssertTrue(model.choose { $0.capo = 2 })
        let capoed = try await show(model, of: piece)
        XCTAssertTrue(model.pickChord(0, at: .zero))
        guard case let .chord(held, heldShape, fret)? = model.card?.subject else { return XCTFail("the chord's card under the capo") }
        XCTAssertEqual(fret, 2)
        XCTAssertNotEqual(held.symbol, held.shape, "the hand holds one shape, the guitar sounds another")
        if let heldShape { XCTAssertEqual(capoed.sounds(heldShape), held.symbol, "the card says what it sounds") }
        XCTAssertEqual(russian.format("guitar.chordCard.sounds", "2", "Bm"), "С каподастром на 2 ладу звучит Bm.")
        XCTAssertEqual(russian["guitar.chordCard.found"], "Найден движком по нотам")
        XCTAssertEqual(russian["guitar.chordCard.unsure"], "Найден движком по нотам, не наверняка")
    }
}
