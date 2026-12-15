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
}
