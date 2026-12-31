import XCTest

@testable import MotiffLab

/// «Спрятать ноты» on the piece screen (2.0 stage 3, `Workspace/PolkaPiece/PolkaHiddenNotes.swift`; brief 4.9.1–4.9.5,
/// 6.8.8; canvas B-09, O-04): what the shelf says of the place, which place is an own phrase or part, which hints are
/// offered of those music-core answers, and what stands on the shelf's right in each state. The closed notes themselves
/// are ClosedNotesTests'.
@MainActor
final class PolkaHiddenNotesTests: XCTestCase {
    private let text = UIText(language: "ru")

    func testTheShelfSaysWhatAToolDoesWithThePlace() {
        XCTAssertNil(PolkaPieceShelfMiddle.state(chords: false, rhythm: false, hidden: false))
        XCTAssertEqual(PolkaPieceShelfMiddle.state(chords: false, rhythm: false, hidden: true).map { text[$0] }, "ноты спрятаны", "IN-46")
        XCTAssertEqual(PolkaPieceShelfMiddle.state(chords: false, rhythm: true, hidden: true), "polkaPiece.rhythm.alone.chip", "what sounds comes before what is seen")
        XCTAssertEqual(PolkaPieceShelfMiddle.state(chords: true, rhythm: true, hidden: true), "polkaPiece.chords.chip")
    }

    func testTheHintsHaveTheirButtonOnTheShelfOnlyWhileTheNotesAreHiddenAndTheWayBackKeepsItsPlace() {
        XCTAssertTrue(PolkaPieceShelfBack.offersHints(hidden: true, leadsBack: false), "B-09")
        XCTAssertFalse(PolkaPieceShelfBack.offersHints(hidden: true, leadsBack: true), "nothing leaves the shelf as the notes hide")
        XCTAssertFalse(PolkaPieceShelfBack.offersHints(hidden: false, leadsBack: false))
    }

    func testAPlaceIsAnOwnPhraseOnlyWhenItIsOneExactly() throws {
        let phrases = try XCTUnwrap(PiecePhrases(answer: KitPiece.phrasesAnswer(ends: [1920, 3840])))
        let second = ScoreSelection(onset: 1920, end: 3840, firstBar: 2, lastBar: 2)
        let inside = ScoreSelection(onset: 1920, end: 2880, firstBar: 2, lastBar: 2)
        XCTAssertEqual(PolkaHiddenNotes.ownName(of: second, in: phrases), "2")
        XCTAssertNil(PolkaHiddenNotes.ownName(of: inside, in: phrases), "a place inside a phrase is not the phrase")
        XCTAssertNil(PolkaHiddenNotes.ownName(of: second, in: nil), "no own phrases")
        XCTAssertNil(PolkaHiddenNotes.ownName(of: nil, in: phrases))
    }

    func testOnlyTheHintsOfThisStageAreOfferedAndAHandsNotesOnlyForAHiddenHand() throws {
        let understanding = try XCTUnwrap(Understanding(answer: """
            {"motif": {"facts": []}, "tryFirst": [{"id": "tryFirst.contour", "text": "Up by steps."},
              {"id": "tryFirst.firstNotes", "text": "Right hand: E5.",
               "places": [{"label": "right hand: E5", "onset": 0, "end": 120, "noteIds": ["n_1"]}]},
              {"id": "tryFirst.key", "text": "A minor."}, {"id": "tryFirst.chords", "text": "Am → E → Am."}]}
            """))
        XCTAssertEqual(PolkaHiddenNotes.hints(understanding, hands: .both, apart: true), [.firstNote, .key, .chords, .right, .left],
                       "no line, rhythm or roll: the line is the musician's to find, the others come with their tools")
        XCTAssertEqual(PolkaHiddenNotes.hints(understanding, hands: .right, apart: true), [.firstNote, .key, .chords, .right],
                       "the left hand shows: no hint for it")
        XCTAssertEqual(PolkaHiddenNotes.hints(understanding, hands: .both, apart: false), [.firstNote, .key, .chords],
                       "the hands cannot be told apart")
        let bare = try XCTUnwrap(Understanding(answer: #"{"motif": {"facts": []}, "tryFirst": []}"#))
        XCTAssertEqual(PolkaHiddenNotes.hints(bare, hands: .both, apart: false), [], "never a guess (E-self-3)")
    }

    /// B-09: the doubt under a taken hint names its bars in numerals on the screen and in words for VoiceOver.
    func testAHintsDoubtIsNumeralsOnTheScreenAndWordsForVoiceOver() throws {
        let understanding = try XCTUnwrap(Understanding(answer: """
            {"motif": {"facts": []}, "tryFirst": [
              {"id": "tryFirst.key", "text": "Похоже, ля минор.", "doubt": "Нужно проверить: 24., 35–36.", "doubtSpoken": "Нужно проверить: такты 24 и 35–36."},
              {"id": "tryFirst.chords", "text": "Am → E → Am."}]}
            """))
        let key = PolkaHiddenNotes.HintWords(try XCTUnwrap(TryFirst.words(.key, understanding)))
        XCTAssertEqual(key.shown, "Похоже, ля минор. Нужно проверить: 24., 35–36.")
        XCTAssertEqual(key.spoken, "Похоже, ля минор. Нужно проверить: такты 24 и 35–36.")
        let chords = PolkaHiddenNotes.HintWords(try XCTUnwrap(TryFirst.words(.chords, understanding)))
        XCTAssertEqual([chords.shown, chords.spoken], ["Am → E → Am.", "Am → E → Am."], "sure of it: the hint alone")
    }

    /// E-closed-15: VoiceOver's element of a bar with hidden notes says so, and no other bar's; shown for the check, the
    /// place's bars say how they were played.
    func testABarSaysThatItsNotesAreHidden() async throws {
        let kit = try await OpenedKitSession.open()
        defer { kit.close() }
        let session = kit.session
        let hiding = session.tools.hiding
        func spoken(_ bar: Int) -> String? { hiding.spoken(bar: bar, ticks: session.player.barBeats.span(bars: bar...bar)) }
        session.phrases.choose(PhrasePlace(unit: kit.units[1]))
        await until { session.phrases.place?.number == "2" }
        XCTAssertNil(spoken(6), "nothing is hidden")
        hiding.hide()
        await until { hiding.closed.notes.contains { $0.right != nil } }
        XCTAssertEqual(spoken(6), session.text["closed.label"])
        XCTAssertNil(spoken(12), "a bar outside the place")
        XCTAssertNil(hiding.spoken(bar: 6, ticks: nil), "before the beats are read")
        hiding.closed.open()
        XCTAssertEqual(spoken(6), "")
        hiding.toggleDiffers(6)
        XCTAssertEqual(spoken(6), session.text["closed.differs.word"])
        XCTAssertNil(spoken(12))
    }

    /// Brief 4.9.1: sight-reading shows the hidden notes, those of the piece read alone: another piece of the stack open aside keeps its own.
    func testSightReadingShowsTheHiddenNotesOfItsPieceAlone() async throws {
        let kit = try await OpenedKitSession.open()
        defer { kit.close() }
        kit.session.phrases.choose(PhrasePlace(unit: kit.units[1]))
        await until { kit.session.phrases.place?.number == "2" }
        kit.session.tools.hiding.hide()
        XCTAssertTrue(kit.session.tools.hiding.hidden)
        PageViewModel.shared.choose(concert: true)
        defer { PageViewModel.shared.choose(concert: false) }
        XCTAssertTrue(kit.session.tools.hiding.hidden, "read at sight in another piece")
        kit.session.startSightReading()
        XCTAssertFalse(kit.session.tools.hiding.hidden)
    }
}
