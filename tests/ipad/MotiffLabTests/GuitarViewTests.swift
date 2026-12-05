import XCTest
import UIKit

@testable import MotiffLab

/// The guitar view on the score (version 1.9, и-1; ADR 0038; UX «Гитара в приложении» 1а/2б/3а): the piece's choice in
/// «Инструмент» kept on this iPad, its Pro part, what is asked of music-core and what sounds, what the page is told, and
/// a real piece's guitar version laid out. The page's part (a tablature's note as the piece's note too):
/// tests/shared/chord-legend.test.mjs and page-guitar.test.mjs; music-core's: GuitarPlaybackTests.
@MainActor
final class GuitarViewTests: XCTestCase {
    private var defaults: UserDefaults!
    private let suite = "GuitarViewTests"

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    private func fields(_ request: String?) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: Data(try XCTUnwrap(request).utf8)) as? [String: Any])
    }

    /// Each piece keeps its own choice on this iPad (`motiff.guitar.<id>`), as its views are kept; none, or one that cannot
    /// be read, is the piano.
    func testTheChoiceIsKeptForEachPieceOnThisIPad() {
        XCTAssertEqual(GuitarChoice.key("p1"), "motiff.guitar.p1")
        XCTAssertEqual(GuitarChoice.saved("p1", in: defaults), GuitarChoice())
        XCTAssertFalse(GuitarChoice().guitar, "the piano by default")
        let chosen = GuitarChoice(instrument: .guitar, level: .melodyAndBass, capo: 2, display: .tab, strategy: .low)
        chosen.keep("p1", in: defaults)
        XCTAssertEqual(GuitarChoice.saved("p1", in: defaults), chosen)
        XCTAssertEqual(GuitarChoice.saved("p2", in: defaults), GuitarChoice(), "another piece has its own")
        defaults.set(Data("{".utf8), forKey: GuitarChoice.key("p3"))
        XCTAssertEqual(GuitarChoice.saved("p3", in: defaults), GuitarChoice())
    }

    /// 2б: «Мелодия» with tab and sound is free; the other levels, a capo set by hand and «Ниже по грифу» are Pro. Without
    /// Pro the view is the free one, the instrument and the notation as chosen.
    func testTheProPartIsEveryLevelButTheMelodyTheCapoAndLowOnTheNeck() {
        let free = GuitarChoice(instrument: .guitar, display: .notes)
        XCTAssertFalse(free.asksPro(from: GuitarChoice()))
        XCTAssertTrue(GuitarChoice(instrument: .guitar, level: .melodyAndBass).asksPro(from: free))
        XCTAssertTrue(GuitarChoice(instrument: .guitar, level: .melodyAndChords).asksPro(from: free))
        XCTAssertTrue(GuitarChoice(instrument: .guitar, capo: 0).asksPro(from: free), "no capo chosen by hand is a capo choice too")
        XCTAssertTrue(GuitarChoice(instrument: .guitar, strategy: .low).asksPro(from: free))
        let kept = GuitarChoice(instrument: .guitar, level: .melodyAndChords, capo: 3)
        var auto = kept
        auto.capo = nil
        XCTAssertFalse(auto.asksPro(from: kept), "a free capo chosen in place of a Pro one")
        var tab = kept
        tab.display = .tab
        XCTAssertFalse(tab.asksPro(from: kept), "a Pro part left as it was asks for nothing")
        let full = GuitarChoice(instrument: .guitar, level: .melodyAndChords, capo: 3, display: .notes, strategy: .low)
        XCTAssertEqual(full.allowed(pro: true), full)
        XCTAssertEqual(full.allowed(pro: false), free)
    }

    /// A Pro part asked for without Pro is not taken and the menu says why; with Pro it is, and kept through a change of the
    /// notation once Pro is gone, so it shows again when the plan allows it; the page shows what is allowed. A Pro part kept
    /// from before, which does not show without Pro, tapped again asks for Pro too (E-guitar-3, 4).
    func testAProChoiceIsRefusedWithoutProAndKeptThroughOtherChanges() {
        let model = GuitarViewModel(defaults: defaults)
        model.open("p1")
        XCTAssertTrue(model.offered)
        XCTAssertTrue(model.choose { $0.instrument = .guitar })
        XCTAssertFalse(model.choose { $0.level = .melodyAndChords })
        XCTAssertTrue(model.proAsked)
        XCTAssertEqual(model.choice.level, .melody)

        model.allow(pro: true)
        XCTAssertFalse(model.proAsked)
        XCTAssertTrue(model.choose { $0.level = .melodyAndChords })
        model.allow(pro: false)
        XCTAssertEqual(model.allowed.level, .melody, "without Pro the free view shows")
        XCTAssertTrue(model.choose { $0.display = .tab }, "the notation is free, the level kept as it was chosen")
        XCTAssertFalse(model.proAsked)
        XCTAssertEqual(model.choice.level, .melodyAndChords)
        XCTAssertEqual(model.choice.display, .tab)

        XCTAssertFalse(model.choose { $0.level = .melodyAndChords }, "the kept Pro level tapped again, not shown without Pro")
        XCTAssertTrue(model.proAsked)
        XCTAssertTrue(model.choose { $0.display = .tab }, "a free option tapped again asks for nothing")
        XCTAssertFalse(model.proAsked)
        XCTAssertTrue(model.choose { $0.capo = nil }, "the free capo, as it shows")
        XCTAssertEqual(model.choice.level, .melodyAndChords)

        let again = GuitarViewModel(defaults: defaults)
        again.open("p1")
        XCTAssertEqual(again.choice, model.choice, "kept for the piece")
        again.open(nil)
        XCTAssertFalse(again.offered, "a view shown over the piece is the piano's")
        XCTAssertEqual(again.choice, GuitarChoice())
    }

    /// «Пальцы» (v1.10, the fingering spec item 10): kept with the piece's choice (one kept before 1.10 still reads, the
    /// fingers off), free (asks for no Pro, shown in the free view), and asked of music-core in the same request as the
    /// rest: with the key moved, and on a guitar draft's view; a request without them stays as before.
    func testTheFingersAreKeptFreeAndAskedInTheSameRequest() throws {
        defaults.set(Data(#"{"instrument":"guitar","level":"melodyAndBass","capo":2,"display":"tab","strategy":"low"}"#.utf8), forKey: GuitarChoice.key("p0"))
        XCTAssertEqual(GuitarChoice.saved("p0", in: defaults), GuitarChoice(instrument: .guitar, level: .melodyAndBass, capo: 2, display: .tab, strategy: .low),
                       "a choice kept before 1.10 reads, the fingers off")
        let model = GuitarViewModel(defaults: defaults)
        model.open("p1")
        XCTAssertTrue(model.choose { $0.instrument = .guitar })
        XCTAssertNil(try fields(model.request(title: "T"))["fingers"], "without «Пальцы» the request is as before")
        XCTAssertTrue(model.choose { $0.fingers = true }, "free")
        XCTAssertFalse(model.proAsked)
        XCTAssertTrue(model.allowed.fingers, "shown without Pro")
        let moved = try fields(model.request(title: "T", semitones: 3))
        XCTAssertEqual(moved["fingers"] as? Bool, true)
        XCTAssertEqual(moved["semitones"] as? Int, 3, "one request carries the key and the fingers")
        XCTAssertEqual(moved["level"] as? String, "melody")
        XCTAssertEqual(GuitarChoice(instrument: .guitar, level: .melodyAndChords, fingers: true).allowed(pro: false), GuitarChoice(instrument: .guitar, fingers: true))
        XCTAssertFalse(GuitarChoice(instrument: .guitar, fingers: true).asksPro(from: GuitarChoice(instrument: .guitar)))

        let again = GuitarViewModel(defaults: defaults)
        again.open("p1")
        XCTAssertTrue(again.choice.fingers, "kept for the piece")
        // A guitar draft's view opened from the piece's shows them too, from drafts.guitar; changed there, the piece keeps its own.
        again.open(nil, draft: DraftViewAnswer.Draft(id: "d_0001", name: "Guitar", places: [], shelf: [], guitar: GuitarDraftVersion(level: .melody, strategy: .comfortable, capo: 0)))
        let draft = try fields(again.request(title: "T"))
        XCTAssertEqual(draft["draft"] as? String, "d_0001")
        XCTAssertEqual(draft["fingers"] as? Bool, true)
        XCTAssertTrue(again.choose { $0.fingers = false })
        XCTAssertNil(try fields(again.request(title: "T"))["fingers"])
        XCTAssertTrue(GuitarChoice.saved("p1", in: defaults).fingers, "a draft's view keeps nothing for the piece")
    }

    /// «Гриф» shows the fingers as «Пальцы» says, the choice being their one owner (lead, 2026-12-04), on the piece's view
    /// and on a guitar draft's, as the version on the page was asked with them: a render asked before the switch moved
    /// lands with a board that matches its page, never by what the answer happens to state; the notes' fingers are the
    /// answer's data.
    func testTheFretboardShowsTheFingersTheVersionWasAskedWith() throws {
        let answers = try FacadeAnswerFixturesTests.answers("guitar.view")
        let fingered = try XCTUnwrap(FacadeAnswer.decode(GuitarViewAnswer.self, answers[1].text, of: "guitar.view"))
        let plain = try XCTUnwrap(FacadeAnswer.decode(GuitarViewAnswer.self, answers[0].text, of: "guitar.view"))
        let pages = ShownPages(pages: [], timemap: "[]", screen: false, changed: false)
        let model = GuitarViewModel(defaults: defaults)
        model.open("p1")
        XCTAssertTrue(model.choose { $0.instrument = .guitar })
        let off = try XCTUnwrap(model.request(title: "T"))
        _ = model.showing(pages, answer: fingered, request: off)
        XCTAssertEqual(model.fretboard?.fingered, false, "«Пальцы» off, though this answer states the positions")
        XCTAssertTrue(model.choose { $0.fingers = true })
        let on = try XCTUnwrap(model.request(title: "T"))
        _ = model.showing(pages, answer: plain, request: off)
        XCTAssertEqual(model.fretboard?.fingered, false, "a render asked before the switch moved: the board as its page")
        _ = model.showing(pages, answer: plain, request: on)
        XCTAssertEqual(model.fretboard?.fingered, true, "the version asked with «Пальцы», whatever its facts state")
        let board = try XCTUnwrap(model.fretboard).at(400, selection: nil, voices: .all)
        XCTAssertEqual(board.spots.map { board.label($0) }, ["4"], "n_0004's finger, from the answer's data")

        model.open(nil, draft: DraftViewAnswer.Draft(id: "d_0001", name: "Guitar", places: [], shelf: [], guitar: GuitarDraftVersion(level: .melody, strategy: .comfortable, capo: 0)))
        let draftOn = try XCTUnwrap(model.request(title: "T"))
        _ = model.showing(pages, answer: plain, request: draftOn)
        XCTAssertEqual(model.fretboard?.fingered, true, "a draft's view: its «Пальцы», taken from the piece's view")
        XCTAssertTrue(model.choose { $0.fingers = false })
        let draftOff = try XCTUnwrap(model.request(title: "T"))
        _ = model.showing(pages, answer: plain, request: draftOff)
        XCTAssertEqual(model.fretboard?.fingered, false)
    }

    /// E-fingering-20: «Пальцы» switched while the guitar version shows changes only what shows: the version laid out
    /// again sounds as the one before, so playback and Цикл carry on.
    func testTheFingersSwitchedLeaveWhatSounds() throws {
        let answers = try FacadeAnswerFixturesTests.answers("guitar.view")
        let plain = try XCTUnwrap(FacadeAnswer.decode(GuitarViewAnswer.self, answers[0].text, of: "guitar.view"))
        let fingered = try XCTUnwrap(FacadeAnswer.decode(GuitarViewAnswer.self, answers[1].text, of: "guitar.view"))
        let pages = ShownPages(pages: [], timemap: "[]", screen: false, changed: false)
        let model = GuitarViewModel(defaults: defaults)
        model.open("p1")
        XCTAssertTrue(model.choose { $0.instrument = .guitar })
        let off = try XCTUnwrap(model.request(title: "T"))
        _ = model.showing(pages, answer: plain, request: off)
        let before = try XCTUnwrap(model.sounding)
        XCTAssertTrue(model.choose { $0.fingers = true })
        let on = try XCTUnwrap(model.request(title: "T"))
        _ = model.showing(pages, answer: fingered, request: on)
        XCTAssertEqual(model.sounding, before)
    }

    /// What sounds: the hands on the piano; on the guitar the version the page shows and one voice, which only «Мелодия и
    /// бас» has two of, so a bass chosen there never leaves the melody silent at another level.
    func testThePlaybackRequestIsTheHandsOrTheGuitarVersionsVoices() throws {
        XCTAssertEqual(Player.notesRequest(hands: .right, guitar: nil, voices: .bass), Player.handsRequest(.right))
        XCTAssertNil(Player.notesRequest(hands: .both, guitar: nil, voices: .all))
        let bass = try fields(Player.notesRequest(hands: .right, guitar: GuitarPlay(level: .melodyAndBass, capo: 2, strategy: .low), voices: .bass))
        XCTAssertEqual(bass["of"] as? String, "guitar")
        XCTAssertEqual(bass["voice"] as? String, "bass")
        XCTAssertEqual(bass["level"] as? String, "melodyAndBass")
        XCTAssertEqual((bass["capo"] as? NSNumber)?.intValue, 2)
        XCTAssertEqual(bass["strategy"] as? String, "low")
        XCTAssertNil(bass["hands"], "the voices, not the hands")
        let melody = try fields(Player.notesRequest(hands: .both, guitar: GuitarPlay(level: .melody, capo: nil, strategy: .comfortable), voices: .bass))
        XCTAssertEqual(melody["voice"] as? String, "all")
        XCTAssertEqual(melody["capo"] as? String, "auto")
        XCTAssertEqual(GuitarChoice(instrument: .guitar, level: .melodyAndBass).play, GuitarPlay(level: .melodyAndBass, capo: nil, strategy: .comfortable))
        XCTAssertNil(GuitarChoice().play, "the piano plays the piece's notes")
    }

    /// music-core's answer reads; the page is told the view on, the legend with its caption in the interface's words, the
    /// chords counted and those the engine is unsure of; under a capo the chord a shape sounds; the piano tells it off.
    func testTheAnswerReadsAndThePageIsToldTheLegend() throws {
        let (_, kept) = try XCTUnwrap(FacadeAnswerFixturesTests.answers("guitar.view").first)
        let answer = try XCTUnwrap(FacadeAnswer.decode(GuitarViewAnswer.self, kept, of: "guitar.view"))
        XCTAssertFalse(answer.mei.isEmpty)
        XCTAssertEqual(answer.shapes.map(\.name), ["Am", "E"])
        XCTAssertNil(answer.shapes[0].frets[0], "string 6 not played in Am")

        let model = GuitarViewModel(defaults: defaults)
        let pages = ShownPages(pages: [], timemap: "[]", screen: false, changed: false)
        XCTAssertTrue(model.showing(pages, answer: answer, request: "a").changed, "another version than the page showed")
        XCTAssertFalse(model.showing(pages, answer: answer, request: "a").changed)
        let told = model.page(UIText(language: "en"))
        XCTAssertEqual(told["on"] as? Bool, true)
        XCTAssertEqual(told["chords"] as? Int, answer.chords.count)
        let legend = try XCTUnwrap(told["legend"] as? [String: Any])
        XCTAssertEqual(legend["caption"] as? String, "Chords found from the notes · no capo needed")
        XCTAssertEqual((legend["shapes"] as? [[String: Any]])?.compactMap { $0["name"] as? String }, ["Am", "E"])
        XCTAssertEqual(model.page(UIText(language: "ru"))["legend"].flatMap { ($0 as? [String: Any])?["caption"] as? String },
                       "Аккорды найдены по нотам · каподастр не нужен")

        let capo = GuitarViewAnswer(mei: "", capo: .init(fret: 2, auto: false), chords: [.init(symbol: "Bm", shape: "Am", uncertain: true), .init(symbol: "F#", shape: "E", uncertain: false)],
                                    shapes: [.init(name: "Am", frets: [nil, 0, 2, 2, 1, 0])], facts: [])
        XCTAssertEqual(capo.sounds(capo.shapes[0]), "Bm")
        XCTAssertEqual(capo.uncertain, [0])
        XCTAssertNil(answer.sounds(answer.shapes[0]), "no capo: it sounds as it is held")

        // A capo with no chords («Мелодия», the capo set by hand) is said alone: the frets count from it.
        let melody = GuitarViewAnswer(mei: "", capo: .init(fret: 3, auto: false), chords: [], shapes: [], facts: [])
        XCTAssertTrue(melody.hasLegend)
        XCTAssertFalse(GuitarViewAnswer(mei: "", capo: .init(fret: 0, auto: true), chords: [], shapes: [], facts: []).hasLegend)
        _ = model.showing(pages, answer: melody, request: "b")
        let alone = try XCTUnwrap(model.page(UIText(language: "en"))["legend"] as? [String: Any])
        XCTAssertEqual(alone["caption"] as? String, "Capo on fret 3")
        XCTAssertEqual((alone["shapes"] as? [Any])?.count, 0)

        XCTAssertTrue(model.showing(pages, answer: nil, request: nil).changed, "back to the piano's notes")
        XCTAssertEqual(model.page(UIText(language: "en"))["on"] as? Bool, false)
        XCTAssertNil(model.sounding, "the piano's notes sound with the piano")
    }

    /// The legend's room under the first page's title, only for a version with chords.
    func testTheGuitarsOptionsLeaveRoomForTheLegend() throws {
        let a4 = Engraver.a4(evenBars: false)
        XCTAssertEqual(Engraver.guitar(a4, legend: false), a4)
        let roomy = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(Engraver.guitar(a4, legend: true).utf8)) as? [String: Any])
        XCTAssertEqual((roomy["bottomMarginHeader"] as? NSNumber)?.intValue, Engraver.legendRoom)
    }

    /// «Инструмент» shows the instrument on by its icon, the kit's image named as the instrument (UX 1а).
    func testEachInstrumentHasItsIcon() {
        for instrument in GuitarChoice.Instrument.allCases {
            XCTAssertNotNil(UIImage(named: "ic-\(instrument.rawValue)"), instrument.rawValue)
        }
    }

    /// E-guitar-10: on the guitar's notes the selection menu offers no Note, whose marker is the piano's notes' and hidden
    /// there; Bookmark, Insights and More stay (they are by bars, which the two share).
    func testTheGuitarsSelectionMenuOffersNoNote() {
        XCTAssertEqual(SelectionActions.offered(viewOnly: false, notes: true, guitar: true), [.bookmark, .insights, .more])
        XCTAssertEqual(SelectionActions.offered(viewOnly: false, notes: false, guitar: true), [.bookmark, .more])
        XCTAssertEqual(SelectionActions.offered(viewOnly: true, notes: true, guitar: true), [])
        XCTAssertTrue(SelectionActions.offered(viewOnly: false, notes: true, guitar: false).contains(.note), "the piano's notes keep it")
    }

    /// E-guitar-6: a version that cannot be worked out is known as failed, so a render does not ask for it again and the
    /// problem line says so once (`guitarPages`); the notes changed, it is asked again.
    func testAVersionThatFailedIsKnownUntilTheNotesChange() async throws {
        let model = GuitarViewModel(defaults: defaults)
        model.open("p1")
        XCTAssertTrue(model.choose { $0.instrument = .guitar })
        let request = try XCTUnwrap(model.request(title: "T"))
        let a4 = Engraver.a4(evenBars: false)
        XCTAssertFalse(model.hasFailed(request, options: a4))
        let made = await model.engraving(request, options: a4, of: 99, text: UIText(language: "en"))
        guard case .failure(let error) = made else { return XCTFail("no piece 99 to work out") }
        XCTAssertEqual(error.message, UIText(language: "en")["guitar.notLaidOut"])
        XCTAssertTrue(model.hasFailed(request, options: a4))
        XCTAssertFalse(model.hasFailed(request, options: Engraver.a4(evenBars: true)), "another layout is its own")
        model.forgetLayouts()
        XCTAssertFalse(model.hasFailed(request, options: a4))
    }

    /// Für Elise as a guitar version: laid out with the A4 options, its tablature's notes named by the piece's, made once
    /// and kept; what sounds is the same version's notes.
    func testARealPiecesGuitarVersionIsLaidOutAndKept() async throws {
        let example = try XCTUnwrap(KitPiece.example)
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        defer { _ = MusicCore.close(piece: piece.id) }
        let model = GuitarViewModel(defaults: defaults)
        model.open("elise")
        XCTAssertNil(model.request(title: example.title), "the piano asks nothing of guitar.view")
        XCTAssertTrue(model.choose { $0.instrument = .guitar })
        let request = try XCTUnwrap(model.request(title: example.title))
        XCTAssertEqual(try fields(request)["display"] as? String, "both")
        let text = UIText(language: "en")
        let (answer, engraving) = try await model.engraving(request, options: Engraver.a4(evenBars: false), of: piece.id, text: text).get()
        XCTAssertTrue(answer.shapes.isEmpty, "«Мелодия» names no chords")
        XCTAssertFalse(engraving.pages.isEmpty)
        XCTAssertTrue(engraving.pages[0].contains("tab-"), "the tablature's notes are named by the piece's")
        let again = try await model.engraving(request, options: Engraver.a4(evenBars: false), of: piece.id, text: text).get()
        XCTAssertEqual(again.1.pages, engraving.pages, "kept, not made again")

        // «Пальцы» (v1.10): another version, its fingers engraved as a suggestion's (the page's plum, Web/score.css).
        XCTAssertTrue(model.choose { $0.fingers = true })
        let fingered = try XCTUnwrap(model.request(title: example.title))
        let (withFingers, laid) = try await model.engraving(fingered, options: Engraver.a4(evenBars: false), of: piece.id, text: text).get()
        XCTAssertTrue(withFingers.facts.contains { $0.id == "guitar.positions" }, "the hand's positions stated with them")
        XCTAssertTrue(laid.pages[0].contains("fing suggested"), "Verovio's class for type=\"suggested\"")

        let play = try XCTUnwrap(model.allowed.play)
        let sounds = try XCTUnwrap(PlaybackScore.read(MusicCore.call(piece: piece.id, "playback", Player.notesRequest(hands: .both, guitar: play, voices: .all))))
        let whole = try XCTUnwrap(PlaybackScore.read(MusicCore.call(piece: piece.id, "playback", nil)))
        XCTAssertGreaterThan(sounds.notes.count, 0)
        XCTAssertLessThan(sounds.notes.count, whole.notes.count, "the melody alone")
    }
}
