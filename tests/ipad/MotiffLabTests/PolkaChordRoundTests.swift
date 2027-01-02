import XCTest

@testable import MotiffLab

/// «Аккорды по кругу» on the piece screen (2.0 stage 3, `Workspace/PolkaPiece/PolkaChordRound.swift`,
/// `PolkaChordsContents.swift`, `Playback/PlayerSound.swift`; brief 4.4.15; canvas B-49): music-core's bars as the app
/// reads them, what the player asks to sound, which bar sounds now and next, the chords the page shows over the
/// bars, and what the panel and VoiceOver say of a bar.
final class PolkaChordRoundTests: XCTestCase {
    private typealias Bar = ChordRoundAnswer.Bar
    private let text = UIText(language: "ru")

    private func bar(_ number: Int, _ state: Bar.State, _ symbol: String = "", _ name: String = "") -> Bar {
        Bar(bar: number, onset: Double(number) * 1440, end: Double(number + 1) * 1440, state: state, symbol: symbol, name: name)
    }

    /// The kept answer of `playback.chords` on the example piece decodes whole: the bars of B-49, the pickup and a bar
    /// with no chord silent, the chords named, the unsure ones with no name.
    func testTheKeptAnswerDecodesIntoTheRoundsBars() throws {
        let kept = try XCTUnwrap(FacadeAnswerFixturesTests.answers("chords", call: "playback.chords").first)
        let answer = try XCTUnwrap(FacadeAnswer.decode(ChordRoundAnswer.self, kept.text, of: "playback.chords"))
        XCTAssertTrue(answer.sounds)
        XCTAssertEqual(answer.bars.map(\.bar), Array(0...9))
        XCTAssertEqual(answer.bars.prefix(5).map(\.state), [.silent, .silent, .chord, .chord, .chord])
        XCTAssertEqual(answer.bars[2].symbol, "Am")
        XCTAssertEqual(answer.bars[2].name, "A minor")
        XCTAssertEqual(answer.bars.prefix(5).map(\.function), [.none, .none, .tonic, .dominant, .tonic])
        XCTAssertEqual(answer.bars[8].state, .unnamed)
        XCTAssertEqual(answer.bars[8].symbol, "", "a chord with no name says none")
        XCTAssertEqual(answer.bars.last?.symbol, "Am", "bar 9 is named by the third it brings")
    }

    func testThePlayerAsksForTheChordsOfTheStretchInPlaceOfTheHands() throws {
        let request = try XCTUnwrap(PlayerSound(hands: .right, chords: 960..<6720).request)
        let fields = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(request.utf8)) as? [String: Any])
        XCTAssertEqual(fields["of"] as? String, "chords")
        XCTAssertEqual(fields["span"] as? [String: Int], ["onset": 960, "end": 6720])
        XCTAssertNil(fields["hands"], "the round has no hands")
        XCTAssertEqual(PlayerSound(hands: .right).request, Player.handsRequest(.right), "off, the hands chosen sound again")
        let moved = try XCTUnwrap(PlayerSound(chords: 0..<960, semitones: 2).request)
        XCTAssertEqual((try XCTUnwrap(JSONSerialization.jsonObject(with: Data(moved.utf8)) as? [String: Any]))["semitones"] as? Int, 2)
    }

    /// Review of #1085: «Аккорды по кругу» is not offered where no chord could be named (brief 4.4.15), and the
    /// chords are asked in the key the notes are shown in.
    func testTheRowCannotActWhereNoChordWasNamedAndTheChordsAreAskedInTheKeyShown() {
        XCTAssertFalse(PolkaChordRound.noChord(in: []), "not read yet: nothing is said of nothing")
        XCTAssertTrue(PolkaChordRound.noChord(in: [bar(1, .silent), bar(2, .unnamed)]), "no chord to sound: the row says so")
        XCTAssertFalse(PolkaChordRound.noChord(in: [bar(1, .silent), bar(2, .chord, "Am", "ля минор")]))
        let written = ChordRoundAnswer.fields(0..<2880, semitones: 0, language: "ru")
        XCTAssertNil(written["semitones"], "as written: no key is asked")
        XCTAssertEqual(written["language"] as? String, "ru")
        let moved = ChordRoundAnswer.fields(0..<2880, semitones: -2, language: "ru")
        XCTAssertEqual(moved["semitones"] as? Int, -2, "the key shown, so the chords' names and the notes are in one key")
        XCTAssertEqual(moved["span"] as? [String: Int], ["onset": 0, "end": 2880])
    }

    func testTheBarThatSoundsNowIsTheOneTheCursorIsInAndTheNextWrapsOnlyWhileThePlaceRepeats() {
        let bars = [bar(1, .silent), bar(2, .chord, "Am"), bar(3, .chord, "E")]
        XCTAssertEqual(PolkaChordRound.index(at: 1440, in: bars), 0, "a bar starts at its first tick")
        XCTAssertEqual(PolkaChordRound.index(at: 4319, in: bars), 1)
        XCTAssertNil(PolkaChordRound.index(at: 5760, in: bars), "past the last bar")
        XCTAssertNil(PolkaChordRound.index(at: 0, in: bars), "before the first")
        XCTAssertEqual(PolkaChordRound.next(after: 0, of: 3, looping: false), 1)
        XCTAssertEqual(PolkaChordRound.next(after: 2, of: 3, looping: true), 0, "round again")
        XCTAssertNil(PolkaChordRound.next(after: 2, of: 3, looping: false), "played once, nothing follows the last bar")
        XCTAssertNil(PolkaChordRound.next(after: 0, of: 1, looping: true), "one bar has no next")
    }

    func testThePageShowsAChordOverEachBarThatSoundsAndSaysWhereAChordHasNoName() {
        let marks = PolkaChordRound.marks([bar(1, .silent), bar(2, .chord, "Am"), bar(3, .unnamed), bar(4, .chord, "E")], now: 3, unnamed: "без имени")
        XCTAssertEqual(marks.count, 3, "a silent bar has no mark")
        XCTAssertEqual(marks.map { $0["text"] as? String }, ["Am", "без имени", "E"])
        XCTAssertEqual(marks.map { $0["kind"] as? String }, ["chord", "unnamed", "chord"])
        XCTAssertEqual(marks.map { $0["now"] as? Bool }, [false, false, true])
        XCTAssertEqual(marks.map { $0["tick"] as? Double }, [2880, 4320, 5760])
        var said = bar(5, .chord, "E", "ми мажор")
        said.own = true
        XCTAssertEqual(PolkaChordRound.marks([said], now: nil, unnamed: "")[0]["kind"] as? String, "own", "the musician's stands in their hand")
        XCTAssertEqual(PolkaChordRound.spoken(said, text), "ми мажор, ваш аккорд")
    }

    func testAPanelsBarSaysItsChordSilenceOrNoNameAndVoiceOverHearsItInWords() {
        XCTAssertEqual(PolkaChordCell.words(bar(2, .chord, "Am", "ля минор"), text), "Am")
        XCTAssertEqual(PolkaChordCell.words(bar(1, .silent), text), "тишина")
        XCTAssertEqual(PolkaChordCell.words(bar(8, .unnamed), text), "без имени")
        XCTAssertEqual(PolkaChordRound.spoken(bar(2, .chord, "Am", "ля минор"), text), "ля минор")
        XCTAssertEqual(PolkaChordRound.spoken(bar(2, .chord, "Am7"), text), "Am7", "a kind the words do not name is read by its symbol")
        XCTAssertEqual(PolkaChordRound.spoken(bar(1, .silent), text), "аккорда нет")
        XCTAssertEqual(PolkaChordRound.spoken(bar(8, .unnamed), text), "аккорд без имени, не звучит")
    }

    /// B-49's «Где сопровождение молчит», with no word «такт» (the owner's rule of 22.12): bars by their numbers.
    func testWhereTheAccompanimentIsSilentIsSaidInWordsAndNotAtAllWhereEveryBarSounds() {
        let bars = [bar(1, .silent), bar(2, .chord, "Am"), bar(5, .silent), bar(8, .unnamed)]
        XCTAssertEqual(PolkaChordsContents.silentWords(bars, text), "В 1. и 5. аккорда нет, в 8. у аккорда нет имени: там сопровождение молчит")
        XCTAssertEqual(PolkaChordsContents.silentWords([bar(0, .silent), bar(1, .silent), bar(2, .chord, "Am")], text), "В затакте и 1. аккорда нет: там сопровождение молчит")
        XCTAssertNil(PolkaChordsContents.silentWords([bar(2, .chord, "Am"), bar(3, .chord, "E")], text))
        XCTAssertEqual(PolkaChordsContents.silentWords([bar(8, .unnamed)], UIText(language: "en")), "The chord in 8. has no name: the accompaniment is silent there")
    }
}
