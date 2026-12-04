import XCTest
import UIKit

@testable import MotiffLab

/// «Гриф» (version 1.9, и-2; UX «Гитара в приложении» 1а/3а, the mockup g3-fretboard): music-core's places read, the
/// selection's notes and those sounding at the playhead on their strings and frets (each place once, lit while it
/// sounds), the frets drawn and the capo, the words it says in both languages, where a tap lands, and with «Пальцы» (v1.10)
/// the left hand's fingers on the dots.
@MainActor
final class FretboardTests: XCTestCase {
    private typealias Note = GuitarViewAnswer.Note

    private func note(_ id: String, _ onset: Double, _ end: Double, voice: String = "melody", string: Int, fret: Int,
                      alternatives: [GuitarViewAnswer.Position] = [], finger: Int? = nil) -> Note {
        Note(id: id, voice: voice, pitch: 60, onset: onset, end: end, string: string, fret: fret, alternatives: alternatives, finger: finger)
    }

    /// Bar 1: a (2nd string, fret 1) over the bass b (5th, open); then c at a's place; bar 2: d (3rd string, fret 2).
    private func answer(capo: Int = 0) -> GuitarViewAnswer {
        GuitarViewAnswer(mei: "", capo: .init(fret: capo, auto: false), chords: [], shapes: [], facts: [], notes: [
            note("a", 0, 480, string: 2, fret: 1, alternatives: [.init(string: 3, fret: 6)]),
            note("b", 0, 960, voice: "bass", string: 5, fret: 0),
            note("c", 480, 960, string: 2, fret: 1),
            note("d", 1920, 2400, string: 3, fret: 2),
        ])
    }

    private func selection(_ ids: [String], picked: Bool = false) -> ScoreSelection {
        ScoreSelection(onset: 0, end: 2400, firstBar: 1, lastBar: 2, noteIds: ids, picked: picked ? ids : nil)
    }

    /// music-core's answer carries each note's place and the instrument; a value made without them is the standard guitar.
    func testTheAnswerReadsTheNotesPlacesAndTheInstrument() throws {
        let (_, kept) = try XCTUnwrap(FacadeAnswerFixturesTests.answers("guitar.view").first)
        let answer = try XCTUnwrap(FacadeAnswer.decode(GuitarViewAnswer.self, kept, of: "guitar.view"))
        XCTAssertEqual(answer.instrument, GuitarViewAnswer.Instrument(tuning: [64, 59, 55, 50, 45, 40], frets: 20))
        let first = try XCTUnwrap(answer.notes.first)
        XCTAssertEqual(first.id, "n_0003")
        XCTAssertEqual(first.voice, "melody")
        XCTAssertEqual(first.position, GuitarViewAnswer.Position(string: 1, fret: 0))
        XCTAssertEqual(first.onset, 240)
        XCTAssertEqual(first.end, 360)
        XCTAssertEqual(first.alternatives.first, GuitarViewAnswer.Position(string: 2, fret: 5))
        XCTAssertEqual(GuitarViewAnswer(mei: "", capo: .init(fret: 0, auto: true), chords: [], shapes: [], facts: []).instrument, .standard)
    }

    /// The selection's notes show on their places, each place once; the notes sounding at the playhead are lit, and a lit
    /// place stands for the notes sounding there; without a selection only those sounding show.
    func testTheSelectionsNotesShowAndThoseSoundingAreLit() {
        let board = Fretboard(answer()).at(100, selection: selection(["a", "c", "d"]), voices: .all)
        XCTAssertEqual(board.spots, [
            .init(position: .init(string: 2, fret: 1), lit: true, notes: ["a"]),
            .init(position: .init(string: 3, fret: 2), lit: false, notes: ["d"]),
            .init(position: .init(string: 5, fret: 0), lit: true, notes: ["b"]),
        ])
        XCTAssertEqual(board.sounding.map(\.id), ["a", "b"], "the highest string first")

        let later = Fretboard(answer()).at(1000, selection: selection(["a", "c", "d"]), voices: .all)
        XCTAssertEqual(later.spots.map(\.lit), [false, false], "between the notes nothing sounds")
        XCTAssertEqual(later.spots.first?.notes, ["a", "c"], "a place played twice shows once, for both notes")

        let none = Fretboard(answer()).at(500, selection: nil, voices: .all)
        XCTAssertEqual(none.spots.map(\.notes), [["c"], ["b"]])
    }

    /// Notes picked are the selection's notes; a voice not heard («Голоса»: the melody alone) does not light.
    func testPickedNotesAndTheVoicesHeard() {
        let picked = Fretboard(answer()).at(2000, selection: selection(["d"], picked: true), voices: .all)
        XCTAssertEqual(picked.spots, [.init(position: .init(string: 3, fret: 2), lit: true, notes: ["d"])])
        let melody = Fretboard(answer()).at(100, selection: nil, voices: .melody)
        XCTAssertEqual(melody.sounding.map(\.id), ["a"])
        XCTAssertEqual(GuitarVoices.bass.heard(at: .melodyAndBass), .bass)
        XCTAssertEqual(GuitarVoices.bass.heard(at: .melody), .all, "one line plays whatever was chosen at «Мелодия и бас»")
        XCTAssertTrue(GuitarVoices.all.holds("bass"))
        XCTAssertFalse(GuitarVoices.melody.holds("bass"))
    }

    /// Twelve frets at least, the highest played and one beyond, within the instrument's; a place drawn from the nut with
    /// the capo; the strings named as players name them.
    func testTheFretsTheCapoAndTheStrings() {
        XCTAssertEqual(Fretboard(answer()).at(0, selection: nil, voices: .all).frets, Fretboard.least)
        let capo = Fretboard(answer(capo: 3)).at(0, selection: nil, voices: .all)
        XCTAssertEqual(capo.fromNut(.init(string: 2, fret: 1)), 4)
        var high = answer(capo: 7)
        high.notes.append(note("e", 0, 480, string: 1, fret: 13))
        XCTAssertEqual(Fretboard(high).at(0, selection: nil, voices: .all).frets, 20, "never past the instrument's frets")
        XCTAssertEqual(capo.tuningName, "EADGBE")
        XCTAssertEqual(capo.stringName(1), "e")
        XCTAssertEqual(capo.stringName(2), "B")
        XCTAssertEqual(capo.stringName(6), "E")
    }

    /// The head and the line under the board, in English and Russian: one note sounding with the other places it could
    /// take, several together, none.
    func testTheWords() {
        let en = UIText(language: "en")
        let ru = UIText(language: "ru")
        let board = Fretboard(answer()).at(100, selection: selection(["a", "c", "d"]), voices: .melody)
        XCTAssertEqual(board.place(selection: selection(["a", "c", "d"]), en), "bars 1–2 · 2 places · tuning EADGBE, no capo")
        XCTAssertEqual(board.place(selection: selection(["a", "c", "d"]), ru), "такты 1–2 · 2 позиции · строй EADGBE, без каподастра")
        XCTAssertEqual(board.line(en), "Sounding: string 2, fret 1. Also playable at: string 3, fret 6.")
        XCTAssertEqual(board.line(ru), "Звучит: 2-я струна, 1 лад. Ещё можно: 3-я струна, 6 лад.")
        let together = Fretboard(answer()).at(100, selection: nil, voices: .all)
        XCTAssertEqual(together.line(en), "Sounding together: string 2, fret 1; string 5, open.")
        let capo = Fretboard(answer(capo: 2)).at(1500, selection: nil, voices: .all)
        XCTAssertEqual(capo.place(selection: nil, ru), "строй EADGBE, каподастр на 2 ладу")
        XCTAssertEqual(capo.line(en), en["fretboard.hint"])
    }

    /// A tap lands on the nearest place within a fingertip, never beside the places.
    func testATapLandsOnTheNearestPlace() throws {
        let board = Fretboard(answer()).at(100, selection: selection(["a", "c", "d"]), voices: .all)
        let layout = FretboardLayout(size: CGSize(width: 1000, height: 220), strings: 6, frets: board.frets)
        let d = CGPoint(x: layout.x(2), y: layout.y(3))
        XCTAssertEqual(layout.spot(at: d, of: board)?.notes, ["d"])
        XCTAssertEqual(layout.spot(at: CGPoint(x: d.x + 4, y: d.y - 4), of: board)?.notes, ["d"], "near its middle")
        let open = CGPoint(x: layout.x(0), y: layout.y(5))
        XCTAssertLessThan(open.x, layout.nut, "the open strings before the nut")
        XCTAssertEqual(layout.spot(at: open, of: board)?.notes, ["b"])
        XCTAssertNil(layout.spot(at: CGPoint(x: layout.x(10), y: layout.y(1)), of: board))
        XCTAssertGreaterThan(layout.x(3), layout.wire(2))
        XCTAssertLessThan(layout.x(3), layout.wire(3))
    }

    /// E-guitar-11: a tap selects only a lit place's notes, in place of the selection there is (with «Вернуть»); the notes
    /// picked now, a place not lit, or no place select nothing.
    func testATapSelectsOnlyALitPlacesNotes() throws {
        let board = Fretboard(answer()).at(100, selection: selection(["a", "c", "d"]), voices: .all)
        let lit = try XCTUnwrap(board.spots.first { $0.lit && $0.notes == ["a"] })
        let unlit = try XCTUnwrap(board.spots.first { !$0.lit })
        let alone = try XCTUnwrap(FretboardFrame.pick(lit, selection: nil))
        XCTAssertEqual(alone.notes, ["a"])
        XCTAssertFalse(alone.replaces, "nothing selected: nothing replaced")
        let replacing = try XCTUnwrap(FretboardFrame.pick(lit, selection: selection(["a", "c", "d"])))
        XCTAssertEqual(replacing.notes, ["a"])
        XCTAssertTrue(replacing.replaces, "a new selection in place of the phrase, with «Вернуть»")
        XCTAssertNil(FretboardFrame.pick(lit, selection: selection(["a"], picked: true)), "the same notes again change nothing")
        XCTAssertNil(FretboardFrame.pick(unlit, selection: nil), "a place not lit")
        XCTAssertNil(FretboardFrame.pick(nil, selection: nil), "beside the places")
    }

    /// One board for the version: another selection shows its own places, the playhead moved only what sounds; a note
    /// ends where the next tick no longer sounds it, a long one is found under later onsets.
    func testOneBoardFollowsTheSelectionAndThePlayhead() {
        let board = Fretboard(answer())
        XCTAssertEqual(board.at(100, selection: selection(["d"]), voices: .all).spots.map(\.notes), [["a"], ["d"], ["b"]])
        XCTAssertEqual(board.at(100, selection: selection(["c"]), voices: .all).spots.map(\.notes), [["a"], ["b"]], "another selection")
        XCTAssertEqual(board.at(900, selection: nil, voices: .all).sounding.map(\.id), ["c", "b"], "the bass held under c")
        XCTAssertEqual(board.at(960, selection: nil, voices: .all).sounding.map(\.id), [], "both end at 960")
        XCTAssertEqual(board.at(1920, selection: nil, voices: .all).sounding.map(\.id), ["d"])
    }

    /// «Пальцы» (v1.10): a version asked with "fingers" (music-core then states `guitar.positions`) shows each place's
    /// finger in its dot, 0 on an open string as on the staff; a place the selection plays with two fingers shows none
    /// (E-fingering-17), while lit the finger sounding; the line names it. Without «Пальцы» the dots keep the frets.
    func testWithFingersTheDotsShowTheLeftHandsFingers() {
        let positions = PlacedFact(id: "guitar.positions", text: "The left hand stays in the first position.")
        let fingered = GuitarViewAnswer(mei: "", capo: .init(fret: 0, auto: false), chords: [], shapes: [], facts: [positions], notes: [
            note("a", 0, 480, string: 2, fret: 1, alternatives: [.init(string: 3, fret: 6)], finger: 1),
            note("b", 0, 960, voice: "bass", string: 5, fret: 0, finger: 0),
            note("c", 480, 960, string: 2, fret: 1, finger: 2),
            note("d", 1920, 2400, string: 3, fret: 2, finger: 2),
        ])
        XCTAssertTrue(fingered.fingered)
        let board = Fretboard(fingered)
        let between = board.at(1000, selection: selection(["a", "b", "c", "d"]), voices: .all)
        XCTAssertEqual(between.spots.map(\.finger), [nil, 2, 0], "a and c share a place with two fingers; d's 2; the open string's 0")
        XCTAssertEqual(between.spots.map { between.label($0) }, ["", "2", "0"])
        let playing = board.at(500, selection: selection(["a", "b", "c", "d"]), voices: .all)
        XCTAssertEqual(playing.spots.first, FretboardFrame.Spot(position: .init(string: 2, fret: 1), lit: true, notes: ["c"], finger: 2), "lit: the finger sounding")
        XCTAssertEqual(playing.line(UIText(language: "en")), "Sounding together: string 2, fret 1, finger 2; string 5, open.")
        let alone = board.at(100, selection: nil, voices: .melody)
        XCTAssertEqual(alone.line(UIText(language: "ru")), "Звучит: 2-я струна, 1 лад, палец 1. Ещё можно: 3-я струна, 6 лад.")

        let plain = GuitarViewAnswer(mei: "", capo: fingered.capo, chords: [], shapes: [], facts: [], notes: fingered.notes)
        XCTAssertFalse(plain.fingered, "asked without «Пальцы»: no guitar.positions")
        let frets = Fretboard(plain).at(1000, selection: selection(["a", "b", "c", "d"]), voices: .all)
        XCTAssertEqual(frets.spots.map(\.finger), [nil, nil, nil])
        XCTAssertEqual(frets.spots.map { frets.label($0) }, ["1", "2", "0"], "the frets, as before 1.10")
        XCTAssertEqual(Fretboard(plain).at(100, selection: nil, voices: .melody).line(UIText(language: "en")),
                       "Sounding: string 2, fret 1. Also playable at: string 3, fret 6.")
    }

    /// music-core's answers carry each note's finger; only the one asked with "fingers" is fingered (fixtures:
    /// guitar.view bars 1–4 without, bars 1–2 with; drafts.guitar's view with).
    func testTheAnswersCarryTheFingersAndSayWhetherTheyShow() throws {
        let answers = try FacadeAnswerFixturesTests.answers("guitar.view")
        let plain = try XCTUnwrap(FacadeAnswer.decode(GuitarViewAnswer.self, answers[0].text, of: "guitar.view"))
        XCTAssertFalse(plain.fingered)
        XCTAssertEqual(plain.notes.first?.finger, 0, "Für Elise's first E on the open string")
        let fingers = try XCTUnwrap(FacadeAnswer.decode(GuitarViewAnswer.self, answers[1].text, of: "guitar.view"))
        XCTAssertEqual(answers[1].request?["fingers"] as? Bool, true)
        XCTAssertTrue(fingers.fingered)
        XCTAssertEqual(fingers.notes.first { $0.id == "n_0004" }?.finger, 4)
        XCTAssertTrue(fingers.notes.allSatisfy { (0...4).contains($0.finger ?? -1) }, "1 to 4, 0 open")
        let draft = try XCTUnwrap(FacadeAnswerFixturesTests.answers("drafts.guitar").last)
        XCTAssertEqual(draft.request?["fingers"] as? Bool, true)
        XCTAssertTrue(try XCTUnwrap(FacadeAnswer.decode(GuitarViewAnswer.self, draft.text, of: "drafts.guitar")).fingered)
        let lit = Fretboard(fingers).at(400, selection: nil, voices: .all)
        XCTAssertEqual(lit.spots.map { lit.label($0) }, ["4"], "n_0004 on the 2nd string's 4th fret, the 4th finger")
    }
}
