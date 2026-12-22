import XCTest

@testable import MotiffLab

/// The trace of the musician's work (2.0 stage 3, `Workspace/PolkaPiece/PolkaWorkTrace.swift`,
/// `Playback/HeardWhole.swift`; brief 4.3.16, 4.3.17, 7.34; canvas B-106): which stretches were worked at, from the
/// piece's path memory and the takes on the iPad, what is said of one, with no count and no advice, which stretch a
/// touch means, and when a place's notes count as heard whole.
final class PolkaWorkTraceTests: XCTestCase {
    private let text = UIText(language: "ru")

    private func date(_ text: String) throws -> Date {
        try XCTUnwrap(ISO8601DateFormatter().date(from: text))
    }

    private func calendar() throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        return calendar
    }

    private func passed(_ onset: Double, _ end: Double, _ doors: [String], at: String, bars: ClosedRange<Int>) -> PathAnswer.Place {
        PathAnswer.Place(onset: onset, end: end, doors: doors, at: at, firstBar: bars.lowerBound, lastBar: bars.upperBound)
    }

    /// The kept answers of `path.step` decode into what the trace reads: the place's bars, its doors and its time,
    /// which music-core writes with seven digits of fraction.
    func testTheKeptPathDecodesWithItsBarsDoorsAndTime() throws {
        let kept = try FacadeAnswerFixturesTests.answers("path", call: "path.step")
        let last = try XCTUnwrap(FacadeAnswer.decode(PathAnswer.self, try XCTUnwrap(kept.last).text, of: "path.step"))
        let first = try XCTUnwrap(last.places.first)
        XCTAssertEqual(first.span, 0..<2880)
        XCTAssertEqual([first.firstBar, first.lastBar], [0, 4])
        XCTAssertFalse(first.doors.isEmpty)
        XCTAssertNotNil(VersionEntry.date(first.at), first.at)
        XCTAssertTrue(last.places.contains { $0.doors.contains("listen") })
        let places = WorkTrace.places(path: last.places, takes: []) { _ in nil }
        XCTAssertEqual(places.count, last.places.count)
        XCTAssertTrue(places.contains(where: \.heardWhole))
    }

    func testAStretchIsOneEntryFromThePathAndTheTakesInThePiecesOrder() throws {
        let path = [
            passed(5760, 11520, ["tryFirst"], at: "2026-12-20T10:00:00.0000000+00:00", bars: 5...8),
            passed(0, 5760, ["listen", "howToPlay"], at: "2026-12-19T10:00:00.0000000+00:00", bars: 1...4),
        ]
        let takes = [
            Take(id: "a", onset: 5760, end: 11520, recorded: try date("2026-12-21T18:00:00Z"), milliseconds: 9000),
            Take(id: "b", onset: 5760, end: 11520, recorded: try date("2026-12-20T09:00:00Z"), milliseconds: 9000),
            Take(id: "c", onset: 23040, end: 28800, recorded: try date("2026-12-18T09:00:00Z"), milliseconds: 9000),
            Take(id: "d", onset: 90000, end: 91000, recorded: try date("2026-12-18T09:00:00Z"), milliseconds: 9000),
        ]
        let places = WorkTrace.places(path: path, takes: takes) { $0.lowerBound == 23040 ? 17...20 : nil }
        XCTAssertEqual(places.map(\.span), [0..<5760, 5760..<11520, 23040..<28800], "in the piece's order; a take whose bars are not known is left out")
        XCTAssertEqual(places.map(\.heardWhole), [true, false, false])
        XCTAssertEqual(places.map(\.tried), [false, true, false])
        XCTAssertEqual(places.map(\.recorded), [false, true, true], "two takes of one place are one entry")
        XCTAssertEqual(places[1].last, try date("2026-12-21T18:00:00Z"), "the latest of the path's time and the takes'")
        XCTAssertEqual([places[2].firstBar, places[2].lastBar], [17, 20])
    }

    /// B-106 without its counts (plan question 9, built by the recommendation): what was done, and when last.
    func testAStretchSaysWhatWasDoneAndWhenLastWithNoCount() throws {
        let now = try date("2026-12-22T09:00:00Z")
        let calendar = try calendar()
        var place = WorkTracePlace(span: 0..<5760, firstBar: 17, lastBar: 22, heardWhole: true, tried: true, recorded: true,
                                   last: try date("2026-12-21T21:15:00Z"))
        XCTAssertEqual(WorkTrace.lines(place, now: now, calendar: calendar, text),
                       ["прослушали целиком", "пробовали сами", "записывали себя", "последний раз вчера"])
        XCTAssertFalse(WorkTrace.lines(place, now: now, calendar: calendar, text).joined().contains(where: \.isNumber), "no count")
        place = WorkTracePlace(span: 0..<5760, firstBar: 17, lastBar: 22, last: try date("2026-12-22T00:41:00Z"))
        XCTAssertEqual(WorkTrace.lines(place, now: now, calendar: calendar, text), ["последний раз сегодня"], "a place older versions kept says only when")
        place.last = try date("2026-12-19T22:10:00Z")
        XCTAssertEqual(WorkTrace.lines(place, now: now, calendar: calendar, text), ["последний раз 19 дек."])
        XCTAssertEqual(WorkTrace.lines(place, now: now, calendar: calendar, UIText(language: "en")), ["last time 19 Dec"])
        XCTAssertEqual(PolkaToolsBar.spoken(place, phrases: nil, now: now, calendar: calendar, text),
                       "Здесь вы работали, такты 17–22: последний раз 19 дек.")
    }

    /// Brief 4.3.16 («на каких отрезках и своих фразах»), 7.1 rule 19: a stretch that is exactly the musician's own
    /// phrase goes by its name, its bars beside it; any other stretch, one inside a phrase too, by its bars alone.
    func testAStretchThatIsAnOwnPhraseGoesByItsNameAndAnyOtherByItsBars() throws {
        let phrases = try XCTUnwrap(PiecePhrases(answer: KitPiece.phrasesAnswer(ends: [7680, 15_360])))
        let last = try date("2026-12-19T22:10:00Z")
        let own = WorkTracePlace(span: 7680..<15_360, firstBar: 5, lastBar: 8, last: last)
        let inside = WorkTracePlace(span: 7680..<9600, firstBar: 5, lastBar: 5, last: last)
        XCTAssertEqual(WorkTrace.name(own, phrases: phrases, pickupBeat: nil, text), PlaceName(name: "Фраза 2", bars: "5–8", own: true))
        XCTAssertEqual(WorkTrace.name(own, phrases: phrases, pickupBeat: nil, UIText(language: "en")).name, "Phrase 2")
        XCTAssertEqual(WorkTrace.name(inside, phrases: phrases, pickupBeat: nil, text), PlaceName(name: "5.", bars: "", own: false))
        XCTAssertEqual(WorkTrace.name(own, phrases: nil, pickupBeat: nil, text), PlaceName(name: "5–8", bars: "", own: false), "no own phrases")
        XCTAssertEqual(WorkTrace.spokenName(own, phrases: phrases, text), "Фраза 2, такты 5–8")
        XCTAssertEqual(WorkTrace.spokenName(inside, phrases: phrases, text), "такт 5")
        XCTAssertEqual(PolkaToolsBar.spoken(own, phrases: phrases, now: try date("2026-12-22T09:00:00Z"), calendar: try calendar(), text),
                       "Здесь вы работали, Фраза 2, такты 5–8: последний раз 19 дек.")
    }

    func testATouchMeansTheStretchWorkedAtLastOfThoseThatHoldIt() throws {
        let whole = WorkTracePlace(span: 0..<11520, firstBar: 1, lastBar: 8, last: try date("2026-12-19T10:00:00Z"))
        let inside = WorkTracePlace(span: 5760..<11520, firstBar: 5, lastBar: 8, last: try date("2026-12-21T10:00:00Z"))
        XCTAssertEqual(WorkTrace.place(at: 6000, in: [whole, inside]), inside)
        XCTAssertEqual(WorkTrace.place(at: 100, in: [whole, inside]), whole)
        XCTAssertNil(WorkTrace.place(at: 11520, in: [whole, inside]), "a stretch ends before its end tick")
    }

    func testAPlaceIsHeardWholeOnlyPlayedFromItsStartToItsEndWithNoJumpOrPause() {
        let place = 960.0..<2880.0
        func pass(_ ticks: [Double], playing: Bool = true, in rule: inout HeardWhole) -> [Bool] {
            ticks.map { rule.heard($0, playing: playing, place: place) }
        }
        var whole = HeardWhole()
        XCTAssertEqual(pass([960, 1100, 1300, 1500, 1700, 1900, 2100, 2300, 2500, 2700], in: &whole).filter { $0 }.count, 1, "once, as it comes to the end")
        XCTAssertEqual(pass([980, 1200, 1400, 1600, 1800, 2000, 2200, 2400, 2600, 2800], in: &whole).filter { $0 }.count, 1, "the next lap is a pass of its own")

        var fromTheMiddle = HeardWhole()
        XCTAssertEqual(pass([1900, 2100, 2300, 2500, 2700, 2850], in: &fromTheMiddle), Array(repeating: false, count: 6))

        var jumped = HeardWhole()
        XCTAssertEqual(pass([960, 1100, 1300, 2600, 2800], in: &jumped), Array(repeating: false, count: 5), "the musician moved the sound ahead")

        var paused = HeardWhole()
        _ = pass([960, 1100, 1300], in: &paused)
        XCTAssertFalse(paused.heard(1300, playing: false, place: place))
        XCTAssertEqual(pass([1500, 1700, 1900, 2100, 2300, 2500, 2700], in: &paused), Array(repeating: false, count: 7), "a pause ends the pass")

        var another = HeardWhole()
        _ = pass([960, 1100, 1300], in: &another)
        XCTAssertFalse(another.heard(1500, playing: true, place: 960..<1700), "another place starts anew")
        XCTAssertFalse(another.heard(1500, playing: true, place: nil), "no place, nothing to hear whole")

        var withLead = HeardWhole()
        XCTAssertEqual(pass([0, 200, 400, 600, 800, 1000, 1200, 1400, 1600, 1800, 2000, 2200, 2400, 2600, 2800], in: &withLead).filter { $0 }.count, 1,
                       "the bar before the place sounds first: the pass starts as the sound enters the place")
    }

    /// «Прослушали целиком» is kept only as the piece sounds whole (review of #1085): both hands with their pitches,
    /// in any key; never one hand alone, «Ритм без высоты», the chords' round, or a rhythm finding's bars heard on
    /// their own.
    func testOnlyThePieceWholeIsAListen() {
        let listens = { (sound: PlayerSound, alone: Bool) in PolkaWorkTrace.listens(playing: true, sound: sound, alone: alone) }
        XCTAssertTrue(listens(PlayerSound(), false))
        XCTAssertTrue(listens(PlayerSound(semitones: 2), false), "another key shown is the piece still")
        XCTAssertFalse(listens(PlayerSound(hands: .left), false), "the left hand alone")
        XCTAssertFalse(listens(PlayerSound(hands: .right, semitones: 2), false), "the right hand alone")
        XCTAssertFalse(listens(PlayerSound(rhythm: true), false), "the rhythm without pitch")
        XCTAssertFalse(listens(PlayerSound(chords: 0..<1920), false), "the chords' round")
        XCTAssertFalse(listens(PlayerSound(), true), "a finding's bars heard on their own, in the place's stead")
        XCTAssertFalse(PolkaWorkTrace.listens(playing: false, sound: PlayerSound(), alone: false), "nothing sounds")
    }
}
