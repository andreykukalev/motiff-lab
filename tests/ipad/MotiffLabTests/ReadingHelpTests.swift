import XCTest

@testable import MotiffLab

/// «Помощь в чтении» (canvas IN-28 to IN-31) and «Как называть ноты» (B-135): one help in the notes at a time, the sign
/// chosen kept as the panel closes, the names music-core answers, and the way to name kept and read. What the page draws:
/// tests/pages/reading-help.mjs.
@MainActor
final class ReadingHelpTests: XCTestCase {
    private let signs = [
        Understanding.Sign(kind: "meter", name: "Размер 3/8", detail: "В такте три восьмые.", place: "", tick: nil),
        Understanding.Sign(kind: "repeat", name: "Повтор", detail: "Сыграйте ещё раз.", place: "такт 8", tick: 5040),
    ]

    func testOneHelpIsInTheNotesAtATime() {
        let model = ReadingHelpModel()
        XCTAssertFalse(model.namesShown, "off until turned on")
        XCTAssertTrue(model.turn(to: .names))
        model.turnNames(true)
        XCTAssertTrue(model.namesShown)
        XCTAssertFalse(model.fingersShown)

        XCTAssertTrue(model.turn(to: .fingers))
        XCTAssertFalse(model.namesShown, "«Пальцы» opened: the names make way")
        XCTAssertFalse(model.fingersShown, "their own switch is off")
        model.turnFingers(true)
        XCTAssertTrue(model.fingersShown)
        XCTAssertTrue(model.turn(to: .signs))
        XCTAssertFalse(model.namesShown || model.fingersShown)

        XCTAssertTrue(model.turn(to: nil))
        XCTAssertTrue(model.fingersShown, "«Показывать в нотах» stays after the panel, both on: the help opened last")
        XCTAssertFalse(model.namesShown)
        model.turnFingers(false)
        XCTAssertTrue(model.namesShown)
        XCTAssertFalse(model.turn(to: nil), "nothing changed, nothing sent")
    }

    func testTheNamesStandInThePlaceChosenOrInThePieceUntilAnotherOneIsOpened() {
        let model = ReadingHelpModel()
        XCTAssertEqual(model.namesAt.stretch(hasPlace: false), .piece)
        XCTAssertEqual(model.namesAt.stretch(hasPlace: true), .chosen)
        model.showNames(at: .piece)
        model.placeChosen()
        XCTAssertEqual(model.namesAt.stretch(hasPlace: true), .piece)
        XCTAssertEqual(model.fingersAt.stretch(hasPlace: true), .chosen, "the fingers have a switch of their own")
        XCTAssertEqual(model.fingersAt.stretch(hasPlace: false), .piece)
        model.showFingers(at: .piece)
        model.placeChosen()
        XCTAssertEqual(model.fingersAt.stretch(hasPlace: true), .piece)
        model.open()
        XCTAssertEqual(model.namesAt.stretch(hasPlace: true), .chosen)
        XCTAssertEqual(model.fingersAt.stretch(hasPlace: true), .chosen)
    }

    func testTheSignChosenIsKeptAsThePanelCloses() {
        let model = ReadingHelpModel()
        _ = model.turn(to: .signs)
        model.show(signs: signs)
        model.choose(sign: 1)
        XCTAssertEqual(model.framed?.tick, 5040)

        _ = model.turn(to: nil)
        XCTAssertNil(model.framed, "no frame in the notes once the panel is closed")
        _ = model.turn(to: .signs)
        model.show(signs: signs)
        XCTAssertEqual(model.chosenSign, 1)
        XCTAssertEqual(model.framed?.sign.kind, "repeat")

        model.show(signs: signs.map { Understanding.Sign(kind: $0.kind, name: $0.name, detail: "по-другому", place: $0.place, tick: $0.tick) })
        XCTAssertEqual(model.chosenSign, 1, "the same signs with notes named another way")

        model.choose(sign: 1)
        XCTAssertNil(model.framed, "its row again lets it go")
        model.choose(sign: 0)
        model.forgetSigns()
        XCTAssertNil(model.chosenSign, "another place has other signs")
    }

    func testASignTouchedInTheNotesChoosesItsRow() {
        let model = ReadingHelpModel()
        _ = model.turn(to: .signs)
        model.touched(sign: 0, at: 720)
        XCTAssertNil(model.chosenSign, "no signs read yet")
        model.show(signs: signs)
        model.touched(sign: 0, at: 720)
        XCTAssertEqual(model.chosenSign, 0)
        XCTAssertEqual(model.framed?.tick, 720, "framed where it was touched")
        model.touched(sign: 0, at: 720)
        XCTAssertEqual(model.touches, 2, "touched again, its row is brought into view again")
        model.touched(sign: 7, at: 0)
        XCTAssertEqual(model.chosenSign, 0)
    }

    func testMusicCoresNamesHaveNoOctave() throws {
        let kept = try FacadeAnswerFixturesTests.answers("reading.anchors")
        XCTAssertFalse(kept.isEmpty)
        for (_, json) in kept {
            let notes = try XCTUnwrap(PieceCore.Answer<ReadingAnchorsAnswer>(json, of: "reading.anchors").value).notes
            XCTAssertTrue(notes.contains(where: \.anchor) && notes.contains { !$0.anchor }, "«Все» and «Опорные» differ")
            XCTAssertTrue(notes.allSatisfy { !$0.name.isEmpty && $0.name.rangeOfCharacter(from: .decimalDigits) == nil })
        }
    }

    func testNotesAreNamedByLettersUntilTheMusicianChooses() throws {
        XCTAssertEqual(NoteNaming([:]), .letters)
        XCTAssertEqual(NoteNaming([NoteNaming.setting: "syllables"]), .syllables)
        XCTAssertEqual(NoteNaming([NoteNaming.setting: "другое"]), .letters)

        let suite = "ReadingHelpTests"
        let store = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { store.removePersistentDomain(forName: suite) }
        XCTAssertEqual(NoteNaming.kept(in: store), .letters)
        store.set([NoteNaming.setting: "syllables"], forKey: DeviceSettings.storeKey)
        XCTAssertEqual(NoteNaming.kept(in: store), .syllables)
    }
}
