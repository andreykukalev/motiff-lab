import XCTest

@testable import MotiffLab

/// MarksModel (S6, ADR 0031 section 3): the layers hidden are the device's, what «Чтение нот» has no switch for the piece's own first; extra information shows a kind only while it is on; the kinds a piece has; the highlight over the selection. Since v1.6 i-10b against a fake score (`MarksScore`): the marks music-core answered and the bookmarks' flags are
/// drawn, and the page hides Check unless its drawer or extra information shows it. What ScoreController did before the
/// move, rule for rule.
@MainActor
final class MarksModelTests: XCTestCase {
    /// The score as the marks see it: what was sent to its page, and what was asked of it.
    @MainActor
    private final class FakeScore: MarksScore {
        @MainActor
        final class Page: ScorePage {
            private(set) var sent: [(command: PageCommand, argument: Any?)] = []
            var commands: [PageCommand] { sent.map { $0.command } }

            func run(_ command: PageCommand, _ argument: Any?) async throws -> Any? {
                sent.append((command, argument))
                return nil
            }

            func post(_ command: PageCommand, _ argument: Any) {
                sent.append((command, argument))
            }
        }

        let page = Page()
        var scorePage: ScorePage { page }
        /// No piece music-core has open: what the marks keep with the piece is refused there and changes nothing here.
        var pieceId: Int32? = 0
        var shown = true
        var checkDrawerOpen = false
        private(set) var versionsDrawn = 0

        func reveal(_ tick: Double) async {}

        func drawVersions() async {
            versionsDrawn += 1
        }
    }

    private var score: FakeScore!

    override func setUp() async throws {
        score = FakeScore()
    }

    /// A model over the fake score, with the device's settings `device` (a piece's own choices over them).
    private func made(device: [String: String] = [:]) -> MarksModel {
        let model = MarksModel { overrides in device.merging(overrides) { _, own in own } }
        model.score = score
        return model
    }

    /// E-settings-reading-2: what an app before 2.0 kept with a piece would leave a switch of «Чтение нот» without effect.
    func testThePiecesOldChoiceOfWhatASwitchShowsIsNotRead() async throws {
        let example = try XCTUnwrap(OpenPiece.example)
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "ru", title: example.title).get()
        addTeardownBlock { _ = MusicCore.close(piece: piece.id) }
        for (layer, value) in [("ink", "off"), ("notes", "on"), ("extra", "on")] {
            _ = MusicCore.call(piece: piece.id, "settings.override", facadeRequest(["id": "layers.\(layer)", "value": value]))
        }
        let model = made(device: ["layers.ink": "on", "layers.notes": "off", "layers.extra": "off"])
        await model.loadSettings(of: piece.id)
        XCTAssertEqual(model.hiddenLayers, ["notes"], "the device's, and the piece's own extra information")
    }

    func testAKindOfExtraInformationShowsOnlyWhileExtraInformationIsOn() {
        for (extra, check) in [("on", "on"), ("off", "on"), ("on", "off")] {
            let model = made(device: ["layers.extra": extra, "layers.check": check])
            model.deviceSettingsChanged()
            XCTAssertEqual(model.extraShown("check"), extra == "on" && check == "on")
            XCTAssertEqual(model.extraShown("taken"), extra == "on", "extra information off hides every kind")
        }
    }

    /// «Чтение нот» of «Настройки» (canvas B-96): the phrases' signs, the places' names and the own digits this iPad hides, an open piece
    /// hides at once, and the piece's own layers stay as they are.
    func testWhatTheDeviceHidesIsHiddenOnThePageOfAnOpenPiece() async throws {
        let store = try XCTUnwrap(UserDefaults(suiteName: "MarksModelTests-\(UUID().uuidString)"))
        let settings = DeviceSettings(store: store)
        await settings.load()
        let model = MarksModel { settings.resolved(overrides: $0) }
        model.score = score
        model.follow(settings)
        XCTAssertTrue(model.fingeringShown, "shown by default")
        func hidden() -> [String]? {
            (score.page.sent.last { $0.command == .layers }?.argument as? [String: Any])?["hidden"] as? [String]
        }
        for layer in ["phrases", "places", "fingering"] {
            settings.set("layers.\(layer)", "off")
            await until { hidden() == ["check", layer] }
            XCTAssertEqual(hidden(), ["check", layer])
            settings.set("layers.\(layer)", "on")
            await until { hidden() == ["check"] }
            XCTAssertEqual(hidden(), ["check"])
        }
        await until { self.score.versionsDrawn == 6 }
        settings.set("playback.follow", "off")
        settings.set("layers.phrases", "off")
        await until { self.score.versionsDrawn > 6 }
        XCTAssertEqual(score.versionsDrawn, 7, "once a change of what shows, never for another setting")
    }

    /// E-settings-reading-2: what the musician writes now shows, with all its switch hides, and the switch says so.
    func testWhatIsWrittenTurnsItsSwitchOn() async throws {
        let settings = DeviceSettings(store: try XCTUnwrap(UserDefaults(suiteName: "MarksModelTests-\(UUID().uuidString)")))
        await settings.load()
        let model = MarksModel { settings.resolved(overrides: $0) }
        model.score = score
        model.follow(settings)
        settings.set(MarksModel.written.map { "layers.\($0)" } + ["layers.phrases"], "off")
        await until { self.score.versionsDrawn == 1 }
        XCTAssertTrue(model.hiddenLayers.isSuperset(of: MarksModel.written + ["phrases"]))
        let drawn = score.versionsDrawn
        model.showWritten()
        XCTAssertTrue(model.hiddenLayers.isDisjoint(with: MarksModel.written), "at once")
        XCTAssertTrue(model.hiddenLayers.contains("phrases"))
        await until { self.score.versionsDrawn > drawn }
        XCTAssertTrue(MarksModel.written.allSatisfy { settings.isOn("layers.\($0)") })
        XCTAssertFalse(settings.isOn("layers.phrases"), "the phrases' switch is its own")
        XCTAssertEqual(score.versionsDrawn, drawn + 1, "one change, drawn once")
    }

    func testTheMarksShownAreWhatMusicCoreAnswered() async {
        let model = made()
        let highlights: [[String: Any]] = [
            ["id": "h1", "span": ["onset": 0, "end": 1920], "colour": "amber"],
            ["id": "h2", "span": ["onset": 0, "end": 960], "colour": "forest"],
        ]
        let ink: [[String: Any]] = Array(repeating: ["id": "s"], count: 4)
        await model.draw(facadeRequest(["highlights": highlights, "ink": ink]))
        XCTAssertEqual(model.markCount, 4)
        XCTAssertEqual(model.marks.highlights.map(\.id), ["h1", "h2"])
        XCTAssertEqual(model.marks.highlights.map(\.colour), ["amber", "forest"])
        XCTAssertEqual(score.page.commands, [.draw, .notes], "the ink, then the notes' markers and the highlights")
        await model.draw(facadeRequest(["error": "refused"]))
        XCTAssertEqual(model.markCount, 4, "a refusal leaves the marks as they were")
        XCTAssertEqual(score.page.commands, [.draw, .notes], "and draws nothing")
    }

    func testThePageHidesCheckUnlessItsDrawerOrExtraInformationShowsIt() async {
        let model = made(device: ["layers.extra": "off", "layers.ink": "off"])
        model.deviceSettingsChanged()
        await until { self.score.versionsDrawn == 1 }
        XCTAssertEqual(score.versionsDrawn, 1, "the device's settings followed: the versions drawn again")
        let before = score.page.sent.count
        await model.applyLayers()
        score.checkDrawerOpen = true
        await model.applyLayers()
        let hidden = score.page.sent.dropFirst(before).map { ($0.argument as? [String: Any])?["hidden"] as? [String] ?? [] }
        XCTAssertEqual(hidden, [["ink", "check"], ["ink"]], "extra information off hides Check; its drawer open shows it")
        score.shown = false
        await model.applyLayers()
        XCTAssertEqual(score.page.sent.count, before + 2, "nothing goes to pages not drawn")
    }

    /// Andrei, 23.12, item 4: a place inside a bar is named with its beats by VoiceOver too, as music-core says it.
    func testAMarginNoteIsSaidByItsAddress() async throws {
        let model = made()
        let note: [String: Any] = ["id": "n1", "text": "Тише", "span": ["onset": 2880, "end": 5760], "bars": ["first": 4, "last": 8],
                                   "address": "4.3–8", "addressSpoken": "с такта 4, доли 3, по такт 8", "createdAt": "2026-12-23T10:00:00Z"]
        await model.draw(facadeRequest(["ink": [Any](), "notes": [note], "highlights": [Any]()]))
        let sent = score.page.sent.compactMap { ($0.argument as? [String: Any])?["notes"] as? [[String: Any]] }.last
        XCTAssertEqual(sent?.first?["label"] as? String, UIText.current.format("margin.markerLabel", "1", "с такта 4, доли 3, по такт 8", "Тише"))
    }

    /// The flags are signs of where the places in the bookmarks start (#1440): the page gets the ticks alone, and none as the last is taken out.
    func testTheBookmarksFlagsStandWhereTheirPlacesStart() async throws {
        let model = made()
        func shelf(_ onsets: [Int]) throws -> BookmarkShelf {
            let bookmarks: [[String: Any]] = onsets.map { ["id": "b\($0)", "title": "Theme", "span": ["onset": $0, "end": $0 + 480], "bars": ["first": 1, "last": 1]] }
            return try XCTUnwrap(BookmarkShelf(answer: facadeRequest(["categories": [Any](), "bookmarks": bookmarks])))
        }
        func drawn() -> [Double]? {
            (score.page.sent.last { $0.command == .bookmarks }?.argument as? [String: Any])?["ticks"] as? [Double]
        }
        model.showBookmarks(try shelf([960, 0]))
        await until { drawn()?.sorted() == [0, 960] }
        XCTAssertEqual(drawn()?.sorted(), [0, 960])
        model.showBookmarks(try shelf([]))
        await until { drawn()?.isEmpty == true }
        XCTAssertEqual(drawn(), [])
    }
}
