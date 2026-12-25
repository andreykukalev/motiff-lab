import UIKit
import XCTest

@testable import MotiffLab

/// «Вся пьеса» (PolkaWholePiece): where a stretch, the sound and a touch lie in the piece drawn small, how large its notes
/// are, what is said of its marks, and the piece engraved and drawn on the iPad itself.
@MainActor
final class PolkaWholePieceTests: XCTestCase {
    /// Four bars of 100 ticks, two on a line, each 50 wide and 20 high with a note at its start and its middle.
    private let bars = PolkaWholeBars(bars: (0..<4).map { index in
        let tick = Double(index) * 100, left = Double(index % 2) * 50, top = Double(index / 2) * 100 + 40
        return PolkaWholeBars.Bar(tick: tick, end: tick + 100, line: index / 2, frame: CGRect(x: left, y: top, width: 50, height: 20),
                                  above: top - 5, below: top + 25,
                                  times: [.init(tick: tick, x: left + 10), .init(tick: tick + 50, x: left + 30), .init(tick: tick + 100, x: left + 50)])
    })

    private func phrase(_ number: Int, _ name: String, _ ticks: Range<Double>) throws -> PhraseUnit {
        var unit = try XCTUnwrap(PiecePhrases(answer: KitPiece.phrasesAnswer(ends: [1920]))?.units.first)
        (unit.number, unit.name, unit.onset, unit.end) = (number, name, ticks.lowerBound, ticks.upperBound)
        return unit
    }

    // MARK: - Where things lie

    func testAStretchGoesLineByLineToTheBarlines() {
        let runs = bars.runs(of: 100..<300)
        XCTAssertEqual(runs.map(\.frame), [CGRect(x: 50, y: 40, width: 50, height: 20), CGRect(x: 0, y: 140, width: 50, height: 20)])
        XCTAssertEqual(runs.map(\.opens), [true, false])
        XCTAssertEqual(runs.map(\.closes), [false, true])
        XCTAssertEqual(runs[0].above, 35)
        XCTAssertEqual(runs[1].below, 165)
        XCTAssertEqual(bars.runs(of: 400..<500), [])
    }

    func testAStretchInsideABarStartsAndEndsAtItsNotes() {
        let runs = bars.runs(of: 50..<150)
        XCTAssertEqual(runs.map(\.frame), [CGRect(x: 30, y: 40, width: 50, height: 20)])
    }

    func testTheSoundGoesFromNoteToNoteAndToTheBarline() throws {
        let bar = try XCTUnwrap(bars.bar(at: 120))
        XCTAssertEqual(bar.tick, 100)
        XCTAssertEqual(bar.x(of: 100), 60)
        XCTAssertEqual(bar.x(of: 125), 70)
        XCTAssertEqual(bar.x(of: 175), 90)
        XCTAssertEqual(bars.bar(at: 400)?.tick, 300, "at the piece's end it stands in its last bar")
        XCTAssertNil(PolkaWholeBars(bars: []).bar(at: 0))
    }

    func testTheSoundMovesInABarWithoutNotesToo() {
        let rests = PolkaWholeBars.Bar(tick: 100, end: 200, line: 0, frame: CGRect(x: 50, y: 0, width: 50, height: 20), above: 0, below: 20,
                                       times: [.init(tick: 100, x: 50), .init(tick: 200, x: 100)])
        XCTAssertEqual([100, 150, 200].map(rests.x(of:)), [50, 75, 100])
    }

    func testATouchFindsItsBarAndTheMarginNone() {
        func bar(_ x: Double, _ y: Double) -> Double? { bars.bar(under: CGPoint(x: x, y: y), reach: 8, across: 0...100)?.tick }
        XCTAssertEqual(bar(60, 50), 100)
        XCTAssertEqual(bar(10, 130), 200, "its noteheads and a little over them are the bar")
        XCTAssertNil(bar(10, 100), "between the lines")
        XCTAssertNil(bar(120, 50), "beside the lines")
        XCTAssertNil(bars.bar(under: CGPoint(x: 10, y: 50), reach: 8, across: 12...88), "on the paper of the side, a bar's staves too")
    }

    func testThePapersLeastMarginGoesOnIntoThePicture() {
        XCTAssertEqual(PolkaWholePiece.touched(600, margin: PolkaSize.paperMargin - 12), 12...588)
        XCTAssertEqual(PolkaWholePiece.touched(600, margin: PolkaSize.paperMargin + 12), 0...600, "a wider margin is paper enough")
    }

    func testTheSheetsActionDoesWhatTheMarginDoes() {
        XCTAssertEqual(PolkaWholePiece.panels(away: false), .hidePanels)
        XCTAssertEqual(PolkaWholePiece.panels(away: true), .showPanels)
    }

    func testTheLinesTakeThePictureWhole() {
        XCTAssertEqual(bars.lines(of: 200), [135, 65])
    }

    // MARK: - How large the notes are

    /// A piece as high as `height` at the usual scale, whose height goes with the scale's square.
    private func fitted(_ height: Double, in room: Double) -> (height: Double?, tried: [Int]) {
        var tried: [Int] = []
        let laid = PolkaWholeEngraving.fitting(room) { scale in
            tried.append(scale)
            let grown = Double(scale) / Double(PolkaWholeEngraving.usual)
            return PolkaWholeEngraving(svg: "\(scale)", timemap: "", height: height * grown * grown)
        }
        return (laid?.height, tried)
    }

    func testAShortPieceHasLargerNotesAndStillFits() throws {
        let short = fitted(300, in: 560)
        XCTAssertGreaterThan(try XCTUnwrap(short.height), 300)
        XCTAssertLessThanOrEqual(try XCTUnwrap(short.height), 560)
        XCTAssertLessThanOrEqual(short.tried.count, PolkaWholeEngraving.layouts)
        XCTAssertLessThanOrEqual(try XCTUnwrap(fitted(20, in: 560).tried.max()), PolkaWholeEngraving.most)
    }

    func testAPieceALittleTooLongHasSmallerNotes() throws {
        XCTAssertLessThanOrEqual(try XCTUnwrap(fitted(640, in: 560).height), 560)
    }

    func testALongPieceKeepsTheUsualNotesAndIsScrolled() {
        let long = fitted(3000, in: 560)
        XCTAssertEqual(long.height, 3000)
        XCTAssertEqual(long.tried, [PolkaWholeEngraving.usual])
    }

    // MARK: - The marks

    func testAPhraseHasItsNameItsNumberOrNothingByTheRoom() throws {
        let theme = try phrase(3, "тема", 0..<200)
        let wide: (String) -> CGFloat = { CGFloat($0.count) * 10 }
        XCTAssertEqual(PolkaWholeMarks.name(of: theme, room: 40, width: wide), "тема")
        XCTAssertEqual(PolkaWholeMarks.name(of: theme, room: 39, width: wide), "3")
        XCTAssertNil(PolkaWholeMarks.name(of: theme, room: 9, width: wide))
        XCTAssertEqual(PolkaWholeMarks.name(of: try phrase(4, "", 0..<200), room: 40, width: wide), "4")
    }

    func testTheLegendExplainsOnlyWhatIsThere() throws {
        XCTAssertEqual(PolkaWholeMarks().kinds, [])
        XCTAssertEqual(PolkaWholeMarks(place: 0..<100).kinds, [.place])
        XCTAssertEqual(PolkaWholeMarks(phrases: [try phrase(1, "", 0..<200)], place: 0..<100, worked: [0..<100]).kinds, [.phrases, .place, .worked])
    }

    func testVoiceOverSaysWhatABarHolds() throws {
        let text = UIText(language: "ru")
        let marks = PolkaWholeMarks(phrases: [try phrase(2, "тема", 100..<300)], place: 100..<200, worked: [0..<200], hidden: 300..<400)
        XCTAssertEqual(marks.words(of: 0..<100, beats: BarBeats(), text), "здесь вы уже работали")
        let second = marks.words(of: 100..<200, beats: BarBeats(), text)
        XCTAssertTrue(second.hasPrefix("Фраза 2, тема"), second)
        XCTAssertTrue(second.hasSuffix("выбранное место, здесь вы уже работали"), second)
        XCTAssertEqual(marks.words(of: 300..<400, beats: BarBeats(), text), "Ноты спрятаны")
    }

    // MARK: - On the iPad

    func testThePieceIsEngravedAndDrawnWithEveryBar() async throws {
        let kit = try await OpenedKitSession.open()
        defer { kit.close() }
        let shown = try await ScorePageOnScreen.offering(.wholePicture)
        let room = CGSize(width: 1130, height: 560)
        let picture = PolkaWholePicture()
        await picture.make(.init(piece: kit.session.piece.id, notes: 0, semitones: 0, room: room), page: shown.page)
        withExtendedLifetime(shown.window) {}
        let drawn = try XCTUnwrap(picture.drawn)
        XCTAssertFalse(picture.failed)
        XCTAssertLessThanOrEqual(drawn.size.height, room.height)
        XCTAssertEqual(drawn.image.size.width / drawn.image.size.height, drawn.size.width / drawn.size.height, accuracy: 0.01)
        XCTAssertEqual(drawn.bars.bars.map(\.tick), kit.session.player.barNumbers.map(\.start), "every bar, where the sound has it")
        await picture.make(.init(piece: kit.session.piece.id, notes: 0, semitones: 0, room: room), page: kit.session.score.scorePage)
        XCTAssertTrue(picture.drawn?.image === drawn.image, "asked again for the same, it is the same picture")
        XCTAssertEqual(drawn.bars.runs(of: kit.units[1].onset..<kit.units[1].end).first?.opens, true)
        XCTAssertEqual(try ink(atTheEdgeOf: drawn), 0, "no brace and no bar's number is cut at the picture's edge (E-whole-13)")
    }

    /// How much ink there is in the first point across of a picture, all the way down.
    private func ink(atTheEdgeOf drawn: PolkaWholePicture.Drawn) throws -> Int {
        let picture = try XCTUnwrap(drawn.image.cgImage)
        let edge = max(1, picture.width / Int(drawn.size.width))
        let context = try XCTUnwrap(CGContext(data: nil, width: edge, height: picture.height, bitsPerComponent: 8, bytesPerRow: edge * 4,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(picture, in: CGRect(x: 0, y: 0, width: picture.width, height: picture.height))
        let pixels = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
        return (0..<edge * picture.height).reduce(0) { $0 + Int(pixels[$1 * 4 + 3]) }
    }

    /// How the notes go out of the picture is tests/pages/whole-piece.mjs'.
    func testAPictureWithNotesHiddenSinceIsNotShown() async throws {
        let kit = try await OpenedKitSession.open(sound: false)
        defer { kit.close() }
        let shown = try await ScorePageOnScreen.offering(.wholePicture)
        let picture = PolkaWholePicture()
        var key = PolkaWholePicture.Key(piece: kit.session.piece.id, notes: 0, semitones: 0, room: CGSize(width: 700, height: 500))
        await picture.make(key, page: shown.page)
        XCTAssertNotNil(picture.shown(hiding: []))
        XCTAssertNil(picture.shown(hiding: ["a"]), "the notes in it are hidden now")
        key.hidden = ["a", "b"]
        await picture.make(key, page: shown.page)
        withExtendedLifetime(shown.window) {}
        XCTAssertNotNil(picture.shown(hiding: ["a", "b"]))
        XCTAssertNotNil(picture.shown(hiding: ["a"]), "a hint gave one back: the picture stays until the next one")
        XCTAssertNil(picture.shown(hiding: ["c"]))
    }

    func testTheWayBackStopsTheSound() async throws {
        let kit = try await OpenedKitSession.open()
        defer { kit.close() }
        let beside = PolkaPlacesBeside(.whole), player = kit.session.player
        player.toggle()
        await until { player.state == .playing }
        XCTAssertEqual(player.state, .playing)
        beside.leave(in: kit.session)
        XCTAssertNil(beside.shown)
        // The transport is the engine's to tell.
        await until { player.state != .playing }
        XCTAssertNotEqual(player.state, .playing)
        PolkaPlacesBeside(.whole).leave(in: kit.session)
        await until(0.3) { player.state == .playing }
        XCTAssertNotEqual(player.state, .playing, "what does not play does not start")
    }

    func testAPageThatDrawsNothingIsToldAsAFailure() async throws {
        let kit = try await OpenedKitSession.open(sound: false)
        defer { kit.close() }
        let picture = PolkaWholePicture()
        await picture.make(.init(piece: kit.session.piece.id, notes: 0, semitones: 0, room: CGSize(width: 700, height: 500)), page: kit.session.score.scorePage)
        XCTAssertNil(picture.drawn)
        XCTAssertTrue(picture.failed)
    }

    func testTheWholePieceStandsOverTheNotesUntilAnAnswerShowsAPlace() async throws {
        let kit = try await OpenedKitSession.open()
        defer { kit.close() }
        let beside = PolkaPlacesBeside()
        kit.session.tools.acts.beside = beside
        beside.showWhole(in: kit.session)
        XCTAssertEqual(beside.shown, .whole)
        let player = kit.session.player
        player.toggle()
        await until { player.state == .playing }
        PolkaPieceAssistant(kit.session).show(BarSpan(1, 2))
        XCTAssertNil(beside.shown)
        await until { player.state != .playing }
        XCTAssertNotEqual(player.state, .playing, "its sound stops, as by «К нотам»")
    }
}
