import SwiftUI
import XCTest

@testable import MotiffLab

/// Words in a narrow row are never cut and never touch its edges (E-notice-1, E-row-1 to 3): a notice's action, a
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

    /// A panel's header in a third of the screen: whatever the panel, its title and «Выше или ниже» whole in one bar (the
    /// run of 1.26 had «Инструме…»); with a larger text the button goes under the title, never past the panel.
    func testAPanelsHeaderInAThirdOfTheScreenCutsNoWord() {
        for text in [ru, UIText.of("en")] {
            for key in ["polkaPiece.tools", "polkaPiece.reading", "polkaPiece.chords", "polkaPiece.takes", "polkaPiece.assistant"] {
                let higher = text["polkaPiece.higherLower"]
                let header = PolkaPanelHeader(title: text[key], titleSpoken: nil, icon: .tools, brassIcon: false,
                                              close: PolkaAction(title: text["polkaPiece.closePanel"]) {}) { narrow in
                    Button(narrow ? higher.polkaInTwo : higher) {}.buttonStyle(.polka(.normal, place: .panel))
                }
                XCTAssertEqual(OfferedSize.of(header, width: third).height, PolkaSize.panelHeader, accuracy: 1, text[key])
                for size in sizes {
                    XCTAssertLessThanOrEqual(OfferedSize.of(header, width: third, at: size).width, third + 1, "\(text[key]) at \(size)")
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

    func testWordsPartOnTwoLinesAtTheSpaceNearestTheirMiddle() {
        XCTAssertEqual("Выше или ниже".polkaInTwo, "Выше или\nниже")
        XCTAssertEqual("Записи себя".polkaInTwo, "Записи\nсебя")
        XCTAssertEqual("Инструменты".polkaInTwo, "Инструменты")
    }

    func testARowOfThePlacesPanelGrowsWithItsWords() {
        let row = PolkaPlacePanelRow(sign: .icon(.metro), title: ru["polkaPiece.countIn"], detail: ru["polkaPiece.countIn.detail"]) {
            Color.clear.frame(width: PolkaSize.reach, height: PolkaSpace.xl)
        }
        XCTAssertGreaterThan(OfferedSize.of(row, width: PolkaSize.panelWidth - 2 * PolkaSpace.lg).height, PolkaSize.reach + PolkaSpace.sm)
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
                let faces = numbers.map { PolkaDropdownFace(caption: text[$0.caption], value: $0.values[0], marked: false, widest: $0.values, tight: true) }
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
