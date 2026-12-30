import UIKit
import WebKit
import XCTest

@testable import MotiffLab

/// What the falling notes' page says of its scale, what sounds at a place, and the bar's modes.
final class RollTests: XCTestCase {
    func testEditNotesIsNoModeOfTheBar() {
        XCTAssertEqual(InteractionMode.inBar, [.navigate, .select, .pen], "the bar has no Edit notes on the iPad")
    }

    func testTheScaleIsReadFromThePagesReport() throws {
        let message: [String: Any] = [
            "bars": 2, "octaves": 4, "auto": true, "timeIn": true, "timeOut": false, "keysIn": true, "keysOut": true, "lower": true, "higher": false,
        ]
        let read = try XCTUnwrap(RollZoom(message))
        XCTAssertEqual(read.bars, 2)
        XCTAssertEqual(read.octaves, 4)
        XCTAssertTrue(read.auto)
        XCTAssertEqual(RollZoomStep.allCases.filter { !read.can($0) }, [.timeOut, .higher], "only the steps the page has no more of")
        XCTAssertNil(RollZoom(["bars": 9, "octaves": 3]), "a report without «Авто» is not read")
    }

    /// The row over the lanes says how much is in view: the number and its word in its plural form.
    func testTheScaleIsSaidInWords() {
        let said = { (value: Double, key: String, language: String) -> String in
            let amount = PolkaZoomAmount(value, key: "polkaPiece.zoom.\(key)", UIText(language: language))
            return "\(amount.number) \(amount.word)"
        }
        XCTAssertEqual([1, 2, 5, 11, 21].map { said($0, "bars", "ru") }, ["1 такт", "2 такта", "5 тактов", "11 тактов", "21 такт"])
        XCTAssertEqual([1, 4, 7, 52.0 / 7].map { said($0, "octaves", "ru") }, ["1 октава", "4 октавы", "7 октав", "7,4 октавы"])
        XCTAssertEqual([1, 4, 52.0 / 7].map { said($0, "octaves", "en") }, ["1 octave", "4 octaves", "7.4 octaves"])
        XCTAssertEqual(said(1, "bars", "en"), "1 bar")
    }

    /// What VoiceOver says at the line of the sound: the notes held there, the lowest first, a pitch two voices hold once.
    func testWhatSoundsAtAPlace() {
        let names = RollAnswer.Names(notes: ["E5", "A2", "E5", "B4"], keyTicks: [0], rows: [], short: ["ми", "ля", "ми", "си"], shortRows: [], octaves: [], voices: [])
        let notes = [0, 480, 76, 0, 0, 0, 0, 0, 960, 45, 0, 0, 0, 0, 240, 240, 76, 0, 0, 0, 0, 480, 480, 71, 0, 0, 0, 0]
        let roll = RollAnswer(ids: ["n1", "n2", "n3", "n4"], notes: notes, bars: [0, 960, 240, 1], end: 960, names: names)
        XCTAssertEqual(roll.sounding(at: 240), [.init(name: "ля", pitch: 45), .init(name: "ми", pitch: 76)])
        XCTAssertEqual(roll.sounding(at: 480), [.init(name: "ля", pitch: 45), .init(name: "си", pitch: 71)], "a note is over at its end")
        XCTAssertEqual(roll.sounding(at: 960), [])
    }

    /// One hand chosen on the shelf: its notes alone, with their names.
    func testTheNotesOfOneHand() {
        let names = RollAnswer.Names(notes: ["E5", "A2", "B4"], keyTicks: [0], rows: [], short: ["ми", "ля", "си"], shortRows: [], octaves: [], voices: [])
        let notes = [0, 480, 76, 0, 0, 2, 0, 0, 960, 45, 1, 0, 1, 0, 480, 480, 71, 0, 0, 0, 0]
        let roll = RollAnswer(ids: ["n1", "n2", "n3"], notes: notes, bars: [0, 960, 240, 1], end: 960, names: names)
        XCTAssertEqual(roll.of(.both).ids, ["n1", "n2", "n3"])
        XCTAssertEqual(roll.of(.right).ids, ["n1"])
        let left = roll.of(.left)
        XCTAssertEqual(left.ids, ["n2"])
        XCTAssertEqual(left.notes, [0, 960, 45, 1, 0, 1, 0])
        XCTAssertEqual(left.sounding(at: 0), [.init(name: "ля", pitch: 45)])
    }

    func testTheNotesThatSoundAreSaidWithTheirOctaves() {
        for (language, said) in [("ru", "4.1, звучат ля большой октавы и ми второй октавы"), ("en", "4.1, sounding: A2 and E5")] {
            let text = UIText(language: language)
            let names = language == "ru" ? ["ля", "ми"] : ["A", "E"]
            let notes = [RollAnswer.Sounding(name: names[0], pitch: 45), RollAnswer.Sounding(name: names[1], pitch: 76)]
            XCTAssertEqual(PolkaLanesModel.spoken(at: "4.1", notes, text), said)
            XCTAssertEqual(PolkaLanesModel.spoken(at: "4.1", [], text), "4.1", "nothing sounds: the place alone")
        }
    }
}

/// The roll's load (v1.4 r-1b): one that fails says so in the roll's place, and the next one that shows notes takes the
/// failure away, so the lanes' place never says they could not be shown over notes it shows.
@MainActor
final class RollLoadTests: XCTestCase {
    private var window: UIWindow?

    override func tearDown() async throws {
        window?.isHidden = true
        window = nil
        try await super.tearDown()
    }

    /// The roll's web view on screen, once its page is ready: it tells the controller so as it defines `window.roll`.
    private func shown(_ roll: RollController) async {
        let shown = UIWindow(frame: CGRect(x: 0, y: 0, width: 1024, height: 400))
        roll.webView.frame = shown.bounds
        shown.addSubview(roll.webView)
        shown.isHidden = false
        window = shown
        for _ in 0..<300 {
            let found = try? await roll.webView.callAsyncJavaScript("return typeof window.roll", arguments: [:], contentWorld: .page)
            if found as? String == "object" { break }
            try? await Task.sleep(for: .milliseconds(100))
        }
        try? await Task.sleep(for: .milliseconds(200))
    }

    /// iPadOS ended the page's process under the fingers: a key pressed must not sound on, nor the player stay held.
    func testWhatIsHeldIsLetGoWhenThePageIsLost() throws {
        let roll = RollController()
        var keys: [String] = []
        var gestures: [PlayheadGesture] = []
        roll.keyPressed = { pitch, down in keys.append("\(pitch) \(down)") }
        roll.playheadGestured = { gestures.append($0) }
        roll.received([.key(pitch: 60, down: true), .key(pitch: 64, down: true), .key(pitch: 64, down: false)])
        roll.received([.drag(["phase": "grab", "handle": "black"]), .drag(["phase": "move", "handle": "black", "tick": 480])])
        roll.pageLost()
        XCTAssertEqual(keys, ["60 true", "64 true", "64 false", "60 false"])
        XCTAssertEqual(gestures, [.grab(.black), .move(480), .release])
        roll.pageLost()
        XCTAssertEqual(gestures.count, 3, "nothing is held any more")
    }

    func testAFailedLoadSaysSoAndALoadThatShowsNotesTakesItAway() async throws {
        let roll = RollController()
        await shown(roll)

        // A piece music-core does not hold: no roll.
        roll.show(9_000_777, semitones: 0, hand: .both, dark: false)
        await until { roll.problem != nil }
        let failedFirst = roll.failed
        XCTAssertTrue(failedFirst, "the roll says it could not be shown")

        let example = try XCTUnwrap(KitPiece.example)
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        defer { _ = MusicCore.close(piece: piece.id) }
        roll.show(piece.id, semitones: 0, hand: .both, dark: false)
        await until { roll.problem == nil }
        let failedAfter = roll.failed
        XCTAssertNil(roll.problem, "a load that showed the notes leaves no failure behind")
        XCTAssertFalse(failedAfter)
    }
}
