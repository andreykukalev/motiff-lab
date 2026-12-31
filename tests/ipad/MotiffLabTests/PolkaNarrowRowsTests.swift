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
                       notice("Закладка на 0:11,8", ru["polkaRecording.saved.name.mark"]),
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
        let named = notice("Закладка на 0:11,8", ru["polkaRecording.saved.name.mark"])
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

    /// The pencil's capsule in the room the top bar leaves it in a third of the screen: its tools led under a finger, and
    /// «Отменить», «Вернуть» and × whole (E-shelf26-11).
    func testThePencilsCapsuleFitsAThirdOfTheScreen() {
        // Of the bar: its margins, «Библиотека», the gaps, and the eye, the pencil and «Ещё»; «Закладки» stand back (E-toprow-18).
        let controls = PolkaPieceTopBar<EmptyView>.holdsBookmarks(in: third, beside: true) ? 4 : 3
        let room = third - PolkaSpace.sm - PolkaSpace.xs - PolkaSize.control - 2 * PolkaSpace.xs - CGFloat(controls) * PolkaSize.control
        for text in [ru, UIText.of("en")] {
            for tools in [PolkaPencilCapsule.onNotes(writing: .pencil), PolkaPencilCapsule.onPages] {
                let step = PolkaPencilCapsule.Step(can: false) {}
                let pencil = PolkaPencilCapsule(text: text, tools: tools, chosen: tools[0], choose: { _ in }, undo: step, redo: step, done: {})
                XCTAssertLessThanOrEqual(OfferedSize.of(pencil.capsule(named: false, tight: true, led: true), width: room).width, room)
                XCTAssertGreaterThan(room, 3 * PolkaSize.touchMin + PolkaSpace.xl, "some of the tools is in view")
            }
        }
    }

    /// The falling notes' scale in a third of the screen, past the row's own margins: on more lines, no button cut (E-fall-8).
    func testTheLanesScaleFitsAThirdOfTheScreen() {
        let room = third - PolkaSpace.xl - PolkaSpace.lg
        for text in [ru, UIText.of("en")] {
            let zoom = PolkaLanesZoom(shown: .falling, roll: RollController(), half: false, text: text)
            XCTAssertGreaterThan(OfferedSize.of(zoom, width: nil).width, room)
            for size in sizes.prefix(3) {
                XCTAssertLessThanOrEqual(OfferedSize.of(zoom, width: room, at: size).width, room + 1, "at \(size)")
            }
        }
    }

    func testWordsPartOnTwoLinesAtTheSpaceNearestTheirMiddle() {
        XCTAssertEqual("Аккорды по кругу".polkaInTwo, "Аккорды\nпо кругу")
        XCTAssertEqual("Записи себя".polkaInTwo, "Записи\nсебя")
        XCTAssertEqual("Инструменты".polkaInTwo, "Инструменты")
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
        XCTAssertEqual(OfferedSize.of(row, width: popover).height, PolkaSize.reach, accuracy: 1)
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
        let row = PolkaTakeRow(take: take, stretch: nil, wave: nil, playing: false, waits: nil, text: ru,
                               play: {}, compare: {}, remove: {}, hearClick: { _ in })
        let room = PolkaSize.panelWidth - 2 * PolkaSpace.lg - PolkaTakeMeasure.waveWidth - PolkaSpace.sm
        XCTAssertGreaterThan(OfferedSize.of(row, width: room).height, PolkaTakeMeasure.row + PolkaSpace.sm)
    }

    /// What is on for the place stands under its name within the shelf's target at the ordinary text size, so the place is
    /// no higher than without it; words longer than the room, in a large text too, take a second line rather than be cut.
    func testWhatIsOnForThePlaceHasTheRoomForItsWords() {
        for language in ["ru", "en"] {
            let text = UIText.of(language)
            let states = [text["polkaPiece.rhythm.alone.chip"], text["polkaPiece.chords.chip"]]
            for state in states {
                XCTAssertEqual(OfferedSize.of(block(state), width: nil).height, PolkaSize.reach, accuracy: 1, state)
            }
            XCTAssertGreaterThan(OfferedSize.of(block(states.joined(separator: " ")), width: nil, at: .xxxLarge).height,
                                 OfferedSize.of(block("1"), width: nil, at: .xxxLarge).height + PolkaSpace.sm, language)
        }
    }

    private func block(_ state: String) -> PolkaPlaceBlock {
        PolkaPlaceBlock(place: .phrase(name: "Фраза 2", bars: "4.3–8"), spoken: "", clear: PolkaAction(title: "") {},
                        panel: PolkaAction(title: "") {}, state: state)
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

    /// What stands on a chosen card is drawn in the theme of the screen, as the card's own dark `surface-selected` is.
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

    /// The frame goes round what SwiftUI takes the switch for, so that is the whole of it in any version of iPadOS.
    func testTheSwitchIsAsLargeAsItDrawsItself() {
        let drawn = UISwitch().frame.size
        let taken = OfferedSize.of(PolkaSwitch(isOn: .constant(true), name: "", hint: nil).fixedSize(), width: nil)
        XCTAssertEqual(taken.width, drawn.width, accuracy: 0.5)
        XCTAssertEqual(taken.height, drawn.height, accuracy: 0.5)
    }

    /// A cell of 38 for every beat, closer where there is less room, and the beat heard alone in a very narrow one.
    func testTheDotsGiveWayToTheRoom() {
        let dots = PolkaBeatDots(shown: .init(beats: 4, now: 2, silent: false))
        for (room, width) in [(200, 4 * PolkaSize.beatCell), (120, 4 * PolkaSize.beatNowFirst), (60, PolkaSize.beatCell)] as [(CGFloat, CGFloat)] {
            XCTAssertEqual(OfferedSize.of(dots, width: room).width, width, accuracy: 0.5, "in \(room)")
        }
    }
}
