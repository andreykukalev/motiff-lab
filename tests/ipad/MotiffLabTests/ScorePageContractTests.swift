import CoreGraphics
import XCTest

@testable import MotiffLab

/// The score page's contract (decision record 0031, step 2): the app names the functions and decodes the messages listed
/// in tests/contracts/score-page.json, the lists tests/shared/score-page-contract.test.mjs checks the page
/// (Scripts/score/ipad-page) and its types against.
final class ScorePageContractTests: XCTestCase {
    private final class Marker {}

    private func contract() throws -> [String: Any] {
        let url = try XCTUnwrap(Bundle(for: Marker.self).url(forResource: "score-page", withExtension: "json"), "the contract is bundled with the tests")
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    }

    func testTheAppNamesExactlyThePagesFunctions() throws {
        let commands = try XCTUnwrap(contract()["commands"] as? [String])
        XCTAssertEqual(PageCommand.allCases.map(\.rawValue).sorted(), commands.sorted())
    }

    func testTheAppDecodesExactlyThePagesMessages() throws {
        let events = try XCTUnwrap(contract()["events"] as? [String])
        XCTAssertEqual(PageEvent.Kind.allCases.map(\.rawValue).sorted(), events.sorted())
    }

    func testACallNamesItsFunctionAndPassesItsArgument() {
        let (script, arguments) = WebScorePage.script(.reveal, ["start": 960])
        XCTAssertEqual(script, "return motiff.reveal(argument)")
        XCTAssertEqual((arguments["argument"] as? [String: Int])?["start"], 960)
        XCTAssertEqual(WebScorePage.script(.menuClosed, nil).0, "return motiff.menuClosed()")
    }

    func testABarTappedIsItsSpan() {
        let events = PageEvent.events(in: ["bar": ["start": 1920, "end": 3840]])
        guard case let .bar(start, end)? = events.first else { return XCTFail("a bar: \(events)") }
        XCTAssertEqual([start, end], [1920, 3840])
    }

    /// The plate of a try that stands in the piece (#1148): which try, and which of its two buttons.
    func testATrysPlateTouchedSaysWhichAndWhichButton() {
        guard case let .standingTry(at, back)? = PageEvent.events(in: ["standingTry": ["onset": 240, "back": true]]).first else { return XCTFail("a try's plate") }
        XCTAssertEqual(at, 240)
        XCTAssertTrue(back)
    }

    func testAPassageColouredIsItsSpan() {
        let events = PageEvent.events(in: ["coloured": ["start": 480, "end": 1440]])
        guard case let .coloured(start, end)? = events.first else { return XCTFail("a passage coloured: \(events)") }
        XCTAssertEqual([start, end], [480, 1440])
    }

    /// r-1: the mark a card shows at moved on the page (a scroll, a new layout): where its bottom left is now, and its top
    /// (v1.4 a-1); out of sight, it says so.
    func testAMarkMovedCarriesItsPlace() {
        let events = PageEvent.events(in: ["markMoved": ["left": 40.5, "top": 296, "bottom": 320]])
        guard case let .markMoved(point, top)? = events.first else { return XCTFail("a mark moved: \(events)") }
        XCTAssertEqual(point, CGPoint(x: 40.5, y: 320))
        XCTAssertEqual(top, 296)
        XCTAssertEqual(events.first?.markHeight, 24)
        guard case .markAway? = PageEvent.events(in: ["markAway": true]).first else { return XCTFail("a mark out of sight") }
        XCTAssertNil(PageEvent.markAway.markHeight)
    }

    /// v1.9 и-3: a guitar version's tablature note or chord name tapped names the piece's note or the chord's place among
    /// the answer's chords, with where it is, for its card.
    func testATabNoteOrAChordNameTappedCarriesItsPlace() {
        let note = PageEvent.events(in: ["tabNote": "n_0003", "left": 120, "top": 400, "bottom": 416])
        guard case let .tabNote(id, left, bottom, top)? = note.first else { return XCTFail("a tablature's note: \(note)") }
        XCTAssertEqual(id, "n_0003")
        XCTAssertEqual([left, bottom, top], [120, 416, 400])
        XCTAssertEqual(note.first?.markHeight, 16)
        let chord = PageEvent.events(in: ["chordName": 3, "left": 80, "top": 100, "bottom": 118])
        guard case let .chordName(index, left2, bottom2, _)? = chord.first else { return XCTFail("a chord name: \(chord)") }
        XCTAssertEqual(index, 3)
        XCTAssertEqual([left2, bottom2], [80, 118])
    }

    /// v1.7 e-5: the next page's top half over the page, in the document's pixels, and its going.
    func testTheHalfPageAheadCarriesWhereItIs() {
        guard case let .ahead(area)? = PageEvent.events(in: ["ahead": ["left": 40, "top": 16, "right": 740, "bottom": 516]]).first else {
            return XCTFail("the half page ahead")
        }
        XCTAssertEqual(area, CGRect(x: 40, y: 16, width: 700, height: 500))
        guard case .ahead(nil)? = PageEvent.events(in: ["ahead": NSNull()]).first else { return XCTFail("gone") }
    }

    func testAVersionMarkerCarriesItsPlace() {
        let events = PageEvent.events(in: ["performanceBar": 12, "left": 40.5, "top": 280, "bottom": 300])
        XCTAssertEqual(events.count, 1, "left, top and bottom belong to the marker")
        guard case let .performanceBar(bar, left, bottom, top)? = events.first else { return XCTFail("a marker: \(events)") }
        XCTAssertEqual(bar, 12)
        XCTAssertEqual([left, bottom], [40.5, 300])
        XCTAssertEqual(top, 280)
        XCTAssertEqual(events.first?.markHeight, 20, "how high the mark is, for a card above it")
    }

    /// A draft's приём number (v1.1) is a marker that says which it is: the card opens for that occurrence, at the number.
    func testAPriyomNumberCarriesItsKey() {
        let events = PageEvent.events(in: ["performanceBar": 4, "left": 10, "bottom": 20, "technique": "pl_0001/1/4"])
        XCTAssertEqual(events.count, 1)
        guard case let .techniqueNumber(key, left, bottom, _)? = events.first else { return XCTFail("a number: \(events)") }
        XCTAssertEqual(key, "pl_0001/1/4")
        XCTAssertEqual([left, bottom], [10, 20])
    }

    /// A draft's seam diamond (v1.1) is a marker that says which seam it is: its card opens there.
    func testASeamDiamondCarriesItsKey() {
        let events = PageEvent.events(in: ["performanceBar": 5, "left": 30, "bottom": 40, "seam": "pl_0002"])
        XCTAssertEqual(events.count, 1)
        guard case let .seamDiamond(key, left, bottom, _)? = events.first else { return XCTFail("a seam: \(events)") }
        XCTAssertEqual(key, "pl_0002")
        XCTAssertEqual([left, bottom], [30, 40])
    }

    /// A draft's anchor mark (v1.2) is a marker that says which anchor it is: its menu opens there.
    func testAnAnchorMarkCarriesItsKey() {
        let events = PageEvent.events(in: ["performanceBar": 5, "left": 50, "bottom": 60, "anchor": "pl_0001/v_0002/2880"])
        XCTAssertEqual(events.count, 1)
        guard case let .anchorMark(key, left, bottom, _)? = events.first else { return XCTFail("an anchor: \(events)") }
        XCTAssertEqual(key, "pl_0001/v_0002/2880")
        XCTAssertEqual([left, bottom], [50, 60])
    }

    /// A phrase's number and a part's letter tapped on the score (kit «Полка», «Знак своей фразы», «Части фразы») name
    /// what they mark.
    func testAPhraseMarkNamesItsPhraseAndALetterItsPart() {
        guard case .phraseMark(let number)? = PageEvent.events(in: ["phraseMark": 2]).first else { return XCTFail("a phrase's number") }
        XCTAssertEqual(number, 2)
        guard case let .partMark(phrase, part)? = PageEvent.events(in: ["partMark": ["phrase": 3, "part": 1]]).first else { return XCTFail("a part's letter") }
        XCTAssertEqual([phrase, part], [3, 1])
        XCTAssertTrue(PageEvent.events(in: ["partMark": ["phrase": 3]]).isEmpty, "a part needs its place")
        guard case .placeMark(let place)? = PageEvent.events(in: ["placeMark": ["onset": 6720, "end": 8640]]).first else { return XCTFail("a place's name") }
        XCTAssertEqual(place, 6720..<8640)
        XCTAssertTrue(PageEvent.events(in: ["placeMark": ["onset": 6720]]).isEmpty, "a place has an end")
    }

    /// The sign of a place's labels tapped (kit «Полка», «Метки приёмов») names its place and where the sign is.
    func testALabelMarkNamesItsPlaceAndWhereItsSignIs() {
        let fields: [String: Any] = ["onset": 1920, "end": 3840, "left": 40, "top": 100, "right": 180, "bottom": 144]
        guard case let .labelMark(place, sign)? = PageEvent.events(in: ["labelMark": fields]).first else { return XCTFail("a label's sign") }
        XCTAssertEqual(place, 1920..<3840)
        XCTAssertEqual(sign, CGRect(x: 40, y: 100, width: 140, height: 44))
        XCTAssertTrue(PageEvent.events(in: ["labelMark": ["onset": 1920, "end": 3840]]).isEmpty, "a sign needs its box")
        XCTAssertTrue(PageEvent.events(in: ["labelMark": fields.merging(["end": 1920]) { $1 }]).isEmpty, "a place has a length")
    }

    /// Where the labelled places' signs were drawn: each place with its sign's touch target; one without its box is left out.
    func testTheLabelSignsSayWhereTheyWereDrawn() {
        let drawn: [String: Any] = ["onset": 1920, "end": 3840, "left": 40, "top": 900, "right": 180, "bottom": 944]
        guard case .labelSpots(let spots)? = PageEvent.events(in: ["labelSpots": [drawn, ["onset": 3840, "end": 5760]]]).first else {
            return XCTFail("the signs' places")
        }
        XCTAssertEqual(spots, [LabelSpot(place: 1920..<3840, target: CGRect(x: 40, y: 900, width: 140, height: 44))])
    }

    /// The pencil's boundary tool (canvas B-17): a tap sets a boundary or takes away the one there; a boundary dragged
    /// and let go tells where it stood and where it goes.
    func testTheBoundaryToolSetsRemovesAndMoves() {
        guard case let .phraseBoundary(set, false)? = PageEvent.events(in: ["phraseBoundary": ["set": 2880]]).first else { return XCTFail("a boundary set") }
        XCTAssertEqual(set, 2880)
        guard case let .phraseBoundary(gone, true)? = PageEvent.events(in: ["phraseBoundary": ["remove": 5760]]).first else { return XCTFail("a boundary taken away") }
        XCTAssertEqual(gone, 5760)
        XCTAssertTrue(PageEvent.events(in: ["phraseBoundary": [:] as [String: Any]]).isEmpty, "a tap names a tick")
        guard case let .phraseMoved(from, to)? = PageEvent.events(in: ["phraseMoved": ["from": 2880, "to": 2520]]).first else { return XCTFail("a boundary moved") }
        XCTAssertEqual([from, to], [2880, 2520])
        XCTAssertTrue(PageEvent.events(in: ["phraseMoved": ["from": 2880]]).isEmpty, "a move needs both ticks")
    }

    func testTheMenuPutAwayIsNoPlace() {
        guard case .menu(let place)? = PageEvent.events(in: ["menu": NSNull()]).first else { return XCTFail("the menu") }
        XCTAssertNil(place)
    }

    /// v1.11: the playheads' handles carry their top and bottom, the black line's whole length; without them a handle is
    /// the point at its centre.
    func testThePlayheadsHandlesCarryTheirTopAndBottom() {
        let events = PageEvent.events(in: ["heads": [
            ["handle": "black", "x": 120, "y": 300, "top": 210, "bottom": 390],
            ["handle": "blue", "x": 80, "y": 190],
        ]])
        guard case .heads(let grips)? = events.first else { return XCTFail("the playheads' handles: \(events)") }
        XCTAssertEqual(grips, [
            HeadGrip(top: CGPoint(x: 120, y: 210), bottom: CGPoint(x: 120, y: 390)),
            HeadGrip(top: CGPoint(x: 80, y: 190), bottom: CGPoint(x: 80, y: 190)),
        ])
    }

    /// What of the piece the page shows, for the map's frame: the stretch it is over and the lines read there.
    func testWhatThePageShowsIsAStretchAndItsLines() {
        guard case .sheet(let shown)? = PageEvent.events(in: ["sheet": ["start": 480.5, "end": 5_760, "from": 0, "to": 3_840]]).first else { return XCTFail("the sheet") }
        XCTAssertEqual(shown, SheetInView.Shown(stretch: 480.5..<5_760, lines: 0..<3_840))
        XCTAssertTrue(PageEvent.events(in: ["sheet": ["start": 0, "end": 5_760]]).isEmpty, "both are told")
    }

    func testWhatDoesNotDecodeIsLeftOut() {
        XCTAssertTrue(PageEvent.events(in: ["chosen": ["start": 0]]).isEmpty, "a span needs both ends")
        XCTAssertTrue(PageEvent.events(in: ["drag": ["phase": "spin"]]).isEmpty, "an unknown phase")
        XCTAssertTrue(PageEvent.events(in: ["somethingNew": true]).isEmpty, "a kind the contract does not list")
    }
}
