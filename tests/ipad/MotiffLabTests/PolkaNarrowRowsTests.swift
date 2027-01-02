import SwiftUI
import XCTest

@testable import MotiffLab

/// Words in a narrow row are never cut and never touch its edges (E-notice-1, E-row-1 to 4): a notice's action, a
/// row of the place's panel, a take's row, the plate of the place's block, the switch inside its frame, the rows of
/// the tempo's window (E-ramp-10), a panel's header and the pencil's capsule in a third of the screen (E-shelf26-11).
@MainActor
final class PolkaNarrowRowsTests: XCTestCase {
    private let sizes: [DynamicTypeSize] = [.large, .xLarge, .xxxLarge, .accessibility1, .accessibility5]
    private let ru = UIText.of("ru")
    /// The width of a third of the screen of the 13-inch iPad.
    private let third: CGFloat = 375

    private func notice(_ text: String, _ action: String) -> PolkaNotice {
        PolkaNotice(text: text, action: PolkaAction(title: action) {})
    }

    /// Laid out in the very width it asked for, a notice keeps all of it: its action gives none of its words' room.
    func testANoticeInItsOwnWidthCutsNothing() {
        let notices = [notice("Место теперь 5–9", ru["polkaPiece.bringBack"]),
                       notice("Закладка на 0:11,8", "Назвать закладку"),
                       notice("Снято: 4.3–8", ru["polkaPiece.bringBack"])]
        for size in sizes {
            for notice in notices {
                let own = OfferedSize.of(notice, width: nil, at: size).width
                XCTAssertEqual(OfferedSize.of(notice, width: own, at: size).width, own, accuracy: 1, "\(notice.text) at \(size)")
            }
        }
    }

    /// Where one line is too narrow the words wrap, then the action goes under them; the notice stays in its room.
    func testANoticeInANarrowWindowGrowsInHeight() {
        let room = 6 * PolkaSize.control
        let named = notice("Закладка на 0:11,8", "Назвать закладку")
        for size in sizes {
            let own = OfferedSize.of(named, width: nil, at: size)
            let narrow = OfferedSize.of(named, width: room, at: size)
            XCTAssertGreaterThan(own.width, room)
            XCTAssertLessThanOrEqual(narrow.width, room + 1, "at \(size)")
            XCTAssertGreaterThan(narrow.height, own.height, "at \(size)")
        }
    }

    /// A panel's bar whole in one line, no word of it cut: at the side of the notes, 320 wide (NE-02), and in a
    /// window, a third of the screen the narrowest (IN-47; the run of 1.26 had «Инструме…»); with a larger
    /// text it never goes past the panel.
    func testAPanelsBarCutsNoWord() {
        for text in [ru, UIText.of("en")] {
            let close = PolkaAction(title: text["polkaPiece.closePanel"]) {}
            for key in ["polkaPiece.tools", "polkaPiece.reading", "polkaPiece.chords", "polkaPiece.takes", "polkaPiece.assistant"] {
                let beside = PolkaPanelHeader(title: text[key], icon: .tools, close: close)
                let window = PolkaPanelWindowBar(title: text[key], close: close)
                XCTAssertEqual(OfferedSize.of(beside, width: PolkaSize.panelWidthNarrow).height, PolkaSize.panelHeader, accuracy: 1, text[key])
                XCTAssertEqual(OfferedSize.of(window, width: third).height, PolkaBarMeasure.panelWindow, accuracy: 1, text[key])
                for size in sizes {
                    XCTAssertLessThanOrEqual(OfferedSize.of(beside, width: PolkaSize.panelWidthNarrow, at: size).width,
                                             PolkaSize.panelWidthNarrow + 1, "\(text[key]) at \(size)")
                    XCTAssertLessThanOrEqual(OfferedSize.of(window, width: third, at: size).width, third + 1, "\(text[key]) at \(size)")
                }
            }
        }
    }

    /// The pencil's tools in its panel at the foot in a third of the screen, beside the place of its sign: led under a finger, and
    /// «Отменить», «Вернуть» and × whole (E-shelf26-11).
    func testThePencilsToolsFitAThirdOfTheScreen() {
        let room = third - PolkaSize.penBarInset - 3 * PolkaSpace.sm
        for text in [ru, UIText.of("en")] {
            for tools in [PolkaPencilTool.onNotes, PolkaPencilTool.onPages] {
                let pencil = pencilTools(text, tools, chosen: .draw(.pencil))
                XCTAssertLessThanOrEqual(OfferedSize.of(pencil.led, width: room).width, room)
            }
        }
    }

    /// Every tool with its settings stands in one row on the 11-inch iPad on its side, and with «Меню» too (canvas PS-05, ST-13).
    func testThePencilsPanelIsOneRowOnItsSide() {
        let room = PolkaPencilPanelRoom.elevenOnItsSide
        for chosen in PolkaPencilTool.onNotes {
            let one = OfferedSize.of(pencilTools(ru, PolkaPencilTool.onNotes, chosen: chosen), width: room).height
            XCTAssertLessThan(one, 2 * PolkaMeasure.footToolHeight, "\(chosen)")
        }
        XCTAssertLessThan(OfferedSize.of(pencilTools(ru, PolkaPencilTool.onNotes, chosen: .draw(.pencil), menu: {}), width: room).height, 2 * PolkaMeasure.footToolHeight)
    }

    private enum PolkaPencilPanelRoom {
        /// 1194 less the sign's place, the panel's end and its own ends.
        static let elevenOnItsSide = 1_194 - PolkaSize.penBarInset - 3 * PolkaSpace.sm
    }

    private func pencilTools(_ text: UIText, _ tools: [PolkaPencilTool], chosen: PolkaPencilTool, menu: (() -> Void)? = nil) -> PolkaPencilTools<AnyView> {
        let step = PolkaCapsuleSteps.Step(can: false) {}, pen = PenModel()
        if case .draw(let hand) = chosen { pen.pen.take(hand) }
        return PolkaPencilTools(text: text, tools: tools, chosen: chosen, choose: { _ in }, section: {}, note: {}, steps: PolkaPencilSteps(undo: step, redo: step), menu: menu) {
            AnyView(HStack(spacing: 0) { PolkaPenSettings(text: text, pen: pen) })
        }
    }

    /// The falling notes' scale in a third of the screen, past the row's own margins: on more lines, no button cut (E-fall-8).
    func testTheLanesScaleFitsAThirdOfTheScreen() {
        let room = third - PolkaSpace.xl - PolkaSpace.lg
        for text in [ru, UIText.of("en")] {
            let zoom = PolkaLanesZoom(shown: .falling, roll: RollController(), text: text)
            XCTAssertGreaterThan(OfferedSize.of(zoom, width: nil).width, room)
            for size in sizes.prefix(3) {
                XCTAssertLessThanOrEqual(OfferedSize.of(zoom, width: room, at: size).width, room + 1, "at \(size)")
            }
        }
    }

    /// The falling notes' two views give way before their × does (E-large-23).
    func testTheLanesViewsAndTheirCloseFitAThirdOfTheScreen() {
        let room = third - PolkaSpace.md - PolkaSpace.sm
        for text in [ru, UIText.of("en")] {
            let ends = PolkaLanesEnds(shown: .falling, show: { _ in }, close: {}, text: text)
            for size in sizes {
                XCTAssertLessThanOrEqual(OfferedSize.of(ends, width: room, at: size).width, room + 1, "at \(size)")
            }
        }
    }

    /// The panel of the sections being marked, with one chosen, in a third of the screen: its line under its sign, its steps and its × (E-struct-13).
    func testTheSectionsPanelFitsAThirdOfTheScreen() async throws {
        let kit = try await OpenedKitSession.open()
        defer { kit.close() }
        let structure = kit.session.offers.structure
        await structure.own.edit(["sectionFrom": 0])
        structure.marking.begin()
        structure.marking.choose(at: 0)
        XCTAssertNotNil(structure.marking.section)
        let foot = PolkaWholeFoot(session: kit.session, panel: .constant(nil))
        let narrow = OfferedSize.of(foot.environment(\.horizontalSizeClass, .compact), width: third)
        XCTAssertLessThanOrEqual(narrow.width, third + 1)
        XCTAssertGreaterThan(narrow.height, OfferedSize.of(foot.environment(\.horizontalSizeClass, .regular), width: 2 * third).height + PolkaSize.control)
    }

    func testWordsPartOnTwoLinesAtTheSpaceNearestTheirMiddle() {
        XCTAssertEqual("Аккорды по кругу".polkaInTwo, "Аккорды\nпо кругу")
        XCTAssertEqual("Записи себя".polkaInTwo, "Записи\nсебя")
        XCTAssertEqual("Инструменты".polkaInTwo, "Инструменты")
    }

    /// «Что щёлкает» in the metronome's panel (B-44): every name keeps a picture of its bar beside it, the short ones the one whose beats
    /// stand in a column with the other rows'.
    func testEveryClickPatternHasItsPictureBesideItsName() {
        let room = PolkaSize.panelWidth - 2 * PolkaSpace.xl - 2 * PolkaSpace.md
        // A bar of three beats in four, the most places a picture has.
        var bar = ClickBar()
        bar.parts = 4
        bar.levels = [3, 1, 1, 1, 2, 1, 1, 1, 2, 1, 1, 1]
        var betweens = ClickBar()
        betweens.parts = 2
        betweens.levels = [0, 2, 0, 2, 0, 2]
        for text in [ru, UIText.of("en")] {
            for what in ClickPattern.What.allCases {
                let drawn = what == .between ? betweens : bar
                let choice = PolkaClickChoice(title: text["polkaPiece.metronome.what.\(what.rawValue)"], chosen: false) {} picture: { narrow in
                    if narrow { PolkaClickDots(levels: drawn.levels) } else { PolkaClickBarPicture(bar: drawn) }
                }
                XCTAssertLessThanOrEqual(OfferedSize.of(choice.pictured(narrow: what == .between), width: nil).width, room + 1, choice.title)
            }
        }
    }

    func testARowOfThePlacesPanelGrowsWithItsWords() {
        let row = PolkaPlacePanelRow(sign: .icon(.metro), title: ru["polkaPiece.metronome.silence"], detail: ru["polkaPiece.metronome.silence.note"]) {
            Color.clear.frame(width: PolkaSize.reach, height: PolkaSpace.xl)
        }
        XCTAssertGreaterThan(OfferedSize.of(row, width: PolkaSize.panelWidth - 2 * PolkaSpace.lg).height, PolkaSize.reach + PolkaSpace.sm)
    }

    /// E-row-4: at the largest text the button stands under the row's words, which then have the row's whole width (the run
    /// of 1.26 had «+1 посл…»); where all fits on a line, as in portrait, and at the ordinary sizes it stands beside them.
    func testARowOfThePlacesPanelAtTheLargestTextPutsItsButtonUnderItsWords() {
        let words = PolkaTitleAndDetail(title: ru["polkaPiece.addBar"], detail: ru.format("polkaPiece.addBar.becomes", "0.3–5"))
        let row = PolkaPlacePanelRow(sign: .icon(.plus), title: words.title, detail: words.detail) {
            Color.clear.frame(width: PolkaSize.reach, height: PolkaSize.control)
        }
        let popover = PolkaSize.panelWidth, sides = 2 * PolkaSpace.sm
        let room = popover - sides - PolkaMeasure.iconLarge - PolkaSpace.md
        let under = OfferedSize.of(words, width: room, at: .accessibility5).height + PolkaSpace.sm + PolkaSize.control
        XCTAssertEqual(OfferedSize.of(row, width: popover, at: .accessibility5).height, under + sides, accuracy: 1)
        XCTAssertEqual(OfferedSize.of(row, width: 2 * popover, at: .accessibility5).height,
                       OfferedSize.of(words, width: nil, at: .accessibility5).height + sides, accuracy: 1)
        XCTAssertEqual(OfferedSize.of(row, width: popover).height, PolkaSize.control + sides, accuracy: 1)
    }

    /// E-shelf26-12, E-pupitr-top-4: a panel's header, its row of the place and the piece's title grow to the first
    /// accessibility size, and the row is as high as its words however low the panel is.
    func testTheHeadersWordsStopGrowingAtTheFirstAccessibilitySize() {
        let close = PolkaAction(title: "") {}
        let header = PolkaPanelHeader(title: ru["polkaPiece.tools"], titleSpoken: nil, icon: nil, close: close)
        let row = PolkaPanelPlaceRow(place: PolkaPanelPlace(name: "Фраза 1", handwritten: true, bars: "0.3–4.2"))
        let bar = PolkaPieceTopBar(title: "К Элизе", way: .library(close)) { EmptyView() }
        func same(_ view: some View, _ what: String) {
            let first = OfferedSize.of(view, width: nil, at: .accessibility1), largest = OfferedSize.of(view, width: nil, at: .accessibility5)
            XCTAssertEqual(largest.width, first.width, accuracy: 1, what)
            XCTAssertEqual(largest.height, first.height, accuracy: 1, what)
        }
        same(header, "a panel's header")
        same(row, "the row of the place")
        same(bar, "the piece's title")
        let title = OfferedSize.of(Text("К Элизе").polkaText(PolkaType.titlePage), width: nil, at: .accessibility1)
        XCTAssertLessThanOrEqual(title.height, PolkaSize.topbar, "whole in the top bar")
        XCTAssertGreaterThan(OfferedSize.of(row, width: nil, at: .accessibility5).height, PolkaSize.panelContext, "the row grows with its words")
    }

    /// Kit, «‹ Инструменты»: the way back and the place share the one row of 44, at the largest text they stand one under another.
    func testTheWayBackAndThePlaceShareARow() {
        let back = PolkaPanelBack(title: ru["polkaPiece.reading"], spoken: "") {}
        let place = PolkaPanelPlace(name: "Фраза 1", handwritten: true, bars: "0.3–4.2", swatch: false)
        let row = PolkaPanelPlaceRow(place: place, back: back), alone = PolkaPanelPlaceRow(place: nil, back: back)
        XCTAssertEqual(OfferedSize.of(row, width: PolkaSize.panelWidthNarrow).height, PolkaSize.toolsBackRow, accuracy: 1)
        XCTAssertEqual(OfferedSize.of(alone, width: PolkaSize.panelWidthNarrow).height, PolkaSize.toolsBackRow, accuracy: 1)
        XCTAssertLessThanOrEqual(OfferedSize.of(PolkaPanelPlaceRow(place: place.named, back: back), width: nil).width, PolkaSize.panelWidthNarrow,
                                 "the longest way back and the place's name whole")
        XCTAssertGreaterThan(OfferedSize.of(row, width: PolkaSize.panelWidthNarrow, at: .accessibility5).height,
                             OfferedSize.of(alone, width: PolkaSize.panelWidthNarrow, at: .accessibility5).height + PolkaSpace.sm)
    }

    func testATakesRowGrowsWithItsWords() {
        let click = TakeClick(bpm: 144, beats: 3, pattern: ClickPattern().kept, offset: 0)
        let take = Take(id: "a", onset: 0, end: 720, recorded: Date(), milliseconds: 9_000, click: click)
        let row = PolkaTakeRow(take: take, words: .init(take, stretch: nil, ru), wave: nil, playing: false, waits: nil, text: ru,
                               play: {}, compare: {}, remove: {}, hearClick: { _ in })
        let room = PolkaSize.panelWidth - 2 * PolkaSpace.lg - PolkaTakeMeasure.waveWidth - PolkaSpace.sm
        XCTAssertGreaterThan(OfferedSize.of(row, width: room).height, PolkaTakeMeasure.row + PolkaSpace.sm)
    }

    /// What is on for the place stands under its bars within the shelf's target at the ordinary text size, so the place is
    /// no higher than without it.
    func testWhatIsOnForThePlaceHasTheRoomForItsWords() {
        for language in ["ru", "en"] {
            let text = UIText.of(language)
            let states = [text["polkaPiece.rhythm.alone.chip"], text["polkaPiece.chords.chip"]]
            for state in states {
                XCTAssertEqual(OfferedSize.of(block(state), width: nil).height, PolkaSize.reach, accuracy: 1, state)
            }
        }
    }

    private func block(_ state: String) -> PolkaPlaceBlock {
        PolkaPlaceBlock(place: .place(bars: "Такты 4.3–8", under: .said(state)), spoken: "", clear: PolkaAction(title: "") {},
                        panel: PolkaAction(title: "") {})
    }

    /// What the tempo's window has stays inside it in both languages at every text size: the slider with its words, the five ready
    /// shares, the piece's own tempo and the ramp's ladder; the shares stand in one row at the ordinary size (IN-22, IN-23).
    func testTheRowsOfTheTempoWindowStayInsideIt() {
        let room = PolkaSize.speedPopover - 4 * PolkaSpace.sm
        let reading = TempoReading(perMinute: 72, source: "player", piecePerMinute: 80, pieceSource: "notated", player: 72, counted: .eighth)
        for language in ["ru", "en"] {
            let text = UIText.of(language)
            let words = PolkaTempoWords(text, reading)
            let slider = PolkaTempoSlider(name: "", range: TempoShare.range, value: .constant(0.7), whole: 1,
                                          wholeWords: text.format("polkaPiece.tempo.whole", words.beats(1)),
                                          ends: (words.end(TempoShare.range.lowerBound), words.end(TempoShare.range.upperBound)), spoken: "") { _ in }
            let presets = PolkaPresets(name: "", options: PolkaBehavior.tempoPresets.map {
                PolkaOption(value: $0, title: TempoShare.text($0) + "×", detail: words.beats($0))
            }, selection: .constant(1))
            let own = PolkaPieceOwnTempo(reading: reading, text: text) { _ in true }
            let ladder = PolkaTempoLadder(run: TempoRamp.Run(ramp: TempoRamp(), passage: 0..<960, laps: 2), tempo: TempoSetting(), words: words)
            for size in sizes {
                XCTAssertLessThanOrEqual(OfferedSize.of(slider, width: room, at: size).width, room + 1, "the slider, \(language) at \(size)")
                XCTAssertLessThanOrEqual(OfferedSize.of(presets, width: room, at: size).width, room + 1, "the shares, \(language) at \(size)")
                XCTAssertLessThanOrEqual(OfferedSize.of(own, width: room, at: size).width, room + 1, "the piece's tempo, \(language) at \(size)")
                XCTAssertLessThanOrEqual(OfferedSize.of(ladder, width: room, at: size).width, room + 1, "the ladder, \(language) at \(size)")
            }
            XCTAssertEqual(OfferedSize.of(presets, width: room, at: .large).height, PolkaSize.reach, accuracy: 1, language)
        }
    }

    /// What stands on a chosen card is drawn in the theme of the screen, as the card's own `on` is.
    func testAChosenCardKeepsTheScreensTheme() {
        for scheme in [ColorScheme.light, .dark] {
            var seen: ColorScheme?
            let card = SchemeProbe { seen = $0 }.polkaChoiceCard(chosen: true).environment(\.colorScheme, scheme)
            _ = OfferedSize.of(card, width: nil)
            XCTAssertEqual(seen, scheme)
        }
    }

    private struct SchemeProbe: View {
        let report: (ColorScheme) -> Void
        @Environment(\.colorScheme) private var scheme

        var body: some View {
            report(scheme)
            return Color.clear.frame(width: PolkaSize.control, height: PolkaSize.control)
        }
    }

    /// The track is the kit's, its touch as high as any.
    func testTheSwitchIsAsWideAsItsTrackAndATouchHigh() {
        for on in [true, false] {
            let taken = OfferedSize.of(PolkaSwitch(isOn: .constant(on), name: "", hint: nil).fixedSize(), width: nil)
            XCTAssertEqual(taken.width, PolkaSize.toggle.width, accuracy: 0.5)
            XCTAssertEqual(taken.height, PolkaSize.touchMin, accuracy: 0.5)
        }
    }

    /// The bar's dots under the metronome's sign: each in its cell, closer where there is less room, and the beat heard alone in a very narrow one.
    func testTheDotsGiveWayToTheRoom() {
        let cell = PolkaCountMeasure.dotNow, pitch = (PolkaCountMeasure.dotFirst + PolkaCountMeasure.dotRest) / 2 + PolkaCountMeasure.dotGap
        func width(_ beats: Int, in room: CGFloat) -> CGFloat {
            OfferedSize.of(PolkaBeatDots(shown: .init(beats: beats, now: 2, silent: false), place: .shelf), width: room).width
        }
        let plate = PolkaSize.metronomeGroup - PolkaSize.touchMin
        XCTAssertEqual(width(4, in: plate), 3 * pitch + cell, accuracy: 0.5)
        XCTAssertEqual(width(6, in: plate), 5 * (cell + PolkaCountMeasure.dotRest) / 2 + cell, accuracy: 0.5, "six beats are closer")
        XCTAssertEqual(width(12, in: plate), cell, accuracy: 0.5)
    }

    /// The count in the middle of the shelf is never wider than the place it stands over.
    func testTheCountKeepsToThePlacesRoom() throws {
        for beats in [3, 6, 12] {
            let count = try XCTUnwrap(CountIn(to: 0, bars: CountInTests.bars(Double(beats), of: 480, count: 480), ticksPerSecond: 960))
            XCTAssertLessThanOrEqual(OfferedSize.of(PolkaCountBeats(shown: .init(count: count, sounding: 1), place: .shelf), width: PolkaSize.shelfPlace).width,
                                     PolkaSize.shelfPlace + 0.5, "\(beats) beats")
        }
    }
}
