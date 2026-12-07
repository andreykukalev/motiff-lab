import XCTest
@testable import MotiffLab

/// The first hints on Für Elise (v1.12 plan item 5, the lead's decision 2): three, in order, one at a time; each gone for
/// good on this iPad once closed or done, shown or not; «Показать подсказки снова» brings them back; only on the example
/// piece as the app gives it, never on a piece the player brought, whatever its title.
@MainActor
final class FirstHintsTests: XCTestCase {
    private var opened: [Int32] = []

    override func tearDown() async throws {
        for piece in opened { _ = await MusicCore.run { MusicCore.close(piece: piece) } }
        opened = []
    }

    private func defaults() -> UserDefaults {
        UserDefaults(suiteName: "first-hints-\(UUID().uuidString)")!
    }

    func testTheHintsComeInOrderAndEachGoesForGoodOnThisIPad() {
        let store = defaults()
        let hints = FirstHints(defaults: store)
        XCTAssertEqual(hints.current, .play, "a fresh iPad starts with the first")
        hints.finish(.select)
        XCTAssertEqual(hints.current, .play, "a hint done before its turn goes, the one shown stays")
        hints.finish(.play)
        XCTAssertEqual(hints.current, .insights, "the select hint, done already, never comes")
        XCTAssertEqual(FirstHints(defaults: store).current, .insights, "kept on the device at once")
        hints.finish(.insights)
        XCTAssertNil(hints.current)
        XCTAssertNil(FirstHints(defaults: store).current, "gone for good, after a restart too")
    }

    func testShowAgainBringsAllThreeBackFromTheFirst() {
        let store = defaults()
        let hints = FirstHints(defaults: store)
        FirstHint.allCases.forEach(hints.finish)
        hints.showAgain()
        XCTAssertEqual(hints.current, .play)
        XCTAssertTrue(hints.done.isEmpty, "«Показать подсказки снова» has nothing more to bring back")
        XCTAssertEqual(FirstHints(defaults: store).current, .play)
    }

    /// v1.14: the draft's hint stands apart from Für Elise's three: it is not among them nor counted in their steps, it goes
    /// for good on its own, and «Показать подсказки снова» brings it back with them.
    func testTheDraftsHintIsApartFromTheThree() {
        let store = defaults()
        let hints = FirstHints(defaults: store)
        XCTAssertEqual(FirstHint.onExample, [.play, .select, .insights])
        XCTAssertEqual(hints.current(in: [.place]), .place, "a fresh iPad shows it on the first draft")
        hints.finish(.place)
        XCTAssertEqual(hints.current, .play, "Für Elise's hints are not touched")
        XCTAssertNil(FirstHints(defaults: store).current(in: [.place]), "gone for good on this iPad")
        FirstHint.onExample.forEach(hints.finish)
        XCTAssertNil(hints.current, "the three done; the draft's is not one of them")
        hints.showAgain()
        XCTAssertEqual(hints.current(in: [.place]), .place)
    }

    func testEveryHintHasItsWordsInBothLanguages() {
        for language in ["ru", "en"] {
            let text = UIText(language: language)
            for hint in FirstHint.allCases {
                XCTAssertFalse(hint.words(text).hasPrefix("hints."), "\(language): \(hint)")
            }
            XCTAssertEqual(text.format("hints.step", "1", "3"), language == "ru" ? "Подсказка 1 из 3" : "Hint 1 of 3")
        }
    }

    /// E-first-5: the example piece is known by the app's own file it was imported from, its name and its size, so a demo
    /// opened before v1.12 has the hints too; the same notes under another file's name, or other notes under the example's
    /// name, are the player's own piece.
    func testOnlyTheExamplePieceHasTheHints() async throws {
        let example = try XCTUnwrap(OpenPiece.example, "the example piece is in the app")
        let demo = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "ru", title: example.title).get()
        opened.append(demo.id)
        XCTAssertTrue(FirstHints.onExample(demo), "the example as the library opens it")
        var shown = demo
        shown.shownOnly = true
        XCTAssertFalse(FirstHints.onExample(shown), "not on a view shown over the piece")

        let renamed = try await OpenPiece.open(fileName: "Für Elise.musicxml", data: example.data, language: "ru").get()
        opened.append(renamed.id)
        XCTAssertFalse(FirstHints.onExample(renamed), "the same notes from a file of another name are the player's own")

        let kit = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        XCTAssertNotEqual(kit.data.count, example.data.count, "other notes, of another size")
        let named = try await OpenPiece.open(fileName: OpenPiece.exampleFileName, data: kit.data, language: "ru").get()
        opened.append(named.id)
        XCTAssertFalse(FirstHints.onExample(named), "the player's own file named as the example's never has them")
    }
}
