import SwiftUI
import XCTest

@testable import MotiffLab

/// Words in a narrow row are never cut and never touch its edges (E-notice-1, E-row-1 to 4): a notice's action, a
/// row of the place's panel, a take's row, the plate of the place's block, the switch inside its frame, the numbers of
/// «Ускорять по кругу» (E-ramp-10), a panel's header and the pencil's capsule in a third of the screen (E-shelf26-11).
@MainActor
final class PolkaNarrowRowsTests: XCTestCase {
    private let sizes: [DynamicTypeSize] = [.large, .xLarge, .xxxLarge, .accessibility1, .accessibility5]
    private let ru = UIText.of("ru")
    /// The width of a third of the screen of the 13-inch iPad.
    private let third: CGFloat = 375

    private func notice(_ text: String, _ detail: String?, _ action: String) -> PolkaNotice {
        PolkaNotice(text: text, detail: detail, action: PolkaAction(title: action) {})
    }

    /// Laid out in the very width it asked for, a notice keeps all of it: its action gives none of its words' room.
    func testANoticeInItsOwnWidthCutsNothing() {
        let notices = [notice("Место: 4.", "Прежнее место снято.", ru["polkaPiece.bringBack"]),
                       notice("Закладка на 0:11,8", nil, ru["polkaRecording.saved.name.mark"]),
                       notice("Снято: 4.3–8", nil, ru["polkaPiece.bringBack"])]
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
        let named = notice("Закладка на 0:11,8", nil, ru["polkaRecording.saved.name.mark"])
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

    /// The pencil's capsule in the room the top bar leaves it in a third of the screen: its three tools of 44 and «Готово»
    /// whole (the run of 1.26 had «Го…»).
    func testThePencilsCapsuleFitsAThirdOfTheScreen() {
        let room = third - 3 * PolkaSize.control - 4 * PolkaSpace.xs - PolkaSpace.sm
        for text in [ru, UIText.of("en")] {
            let pencil = PolkaPencilCapsule(text: text, chosen: .boundary, choose: { _ in }, canUndo: false, undo: {}, done: {})
            XCTAssertLessThanOrEqual(OfferedSize.of(pencil.capsule(named: false, tight: true), width: nil).width, room)
        }
    }

    /// The falling notes' scale in a third of the screen, past the row's own margins: on more lines, no button cut (E-fall-8).
    func testTheLanesScaleFitsAThirdOfTheScreen() {
        let room = third - PolkaSpace.xl - PolkaSpace.lg
        for text in [ru, UIText.of("en")] {
            let zoom = PolkaLanesZoom(roll: RollController(), text: text)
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
        let row = PolkaPlacePanelRow(sign: .icon(.metro), title: ru["polkaPiece.countIn"], detail: ru["polkaPiece.countIn.detail"]) {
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
        let room = PolkaSize.panelWidth - 2 * PolkaSpace.lg - PolkaMeasure.takeWaveWidth - PolkaSpace.sm
        XCTAssertGreaterThan(OfferedSize.of(row, width: room).height, PolkaMeasure.takeRow + PolkaSpace.sm)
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

    /// The four numbers keep their words whole and on their lines however little width each is offered, so they are of one
    /// height; at the ordinary text size all four stand side by side in the speed's popover (B-65), and at every size they
    /// stay inside it.
    func testTheRampsNumbersAreNeverCut() {
        for language in ["ru", "en"] {
            let text = UIText.of(language)
            let step = { (value: Int) in text.format("polkaPiece.ramp.stepValue", String(value)) }
            let numbers: [(caption: String, values: [String])] = [
                ("polkaPiece.ramp.from", TempoRamp.fromChoices.map(text.percent)), ("polkaPiece.ramp.to", TempoRamp.toChoices.map(text.percent)),
                ("polkaPiece.ramp.step", TempoRamp.stepChoices.map(step)),
                ("polkaPiece.ramp.every", TempoRamp.everyChoices.map { text.count("polkaPiece.laps", $0) })
            ]
            for size in sizes {
                let faces = numbers.map { PolkaDropdownFace(caption: text[$0.caption], value: $0.values[0], widest: $0.values, tight: true) }
                let own = faces.map { OfferedSize.of($0, width: nil, at: size) }
                for (face, whole) in zip(faces, own) {
                    let squeezed = OfferedSize.of(face, width: 0, at: size)
                    XCTAssertEqual(squeezed.width, whole.width, accuracy: 1, "\(face.caption) at \(size)")
                    XCTAssertEqual(squeezed.height, own[0].height, accuracy: 1, "\(face.caption) at \(size)")
                }
                let room = PolkaSize.speedPopover - 4 * PolkaSpace.sm
                let laid = OfferedSize.of(PolkaRampNumbers(tempo: TempoSetting(), text: text), width: room, at: size)
                XCTAssertLessThanOrEqual(laid.width, room + 1, "\(language) at \(size)")
                if size == .large { XCTAssertEqual(laid.height, own[0].height, accuracy: 1, language) }
            }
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
}
