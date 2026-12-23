import SwiftUI
import XCTest

@testable import MotiffLab

/// Words in a narrow row are never cut and never touch its edges (E-notice-1, E-row-1 to 3): a notice's action, a
/// row of the place's panel, a take's row, the plate of the place's block, and the switch inside its frame.
@MainActor
final class PolkaNarrowRowsTests: XCTestCase {
    private let sizes: [DynamicTypeSize] = [.large, .xxxLarge, .accessibility1, .accessibility5]
    private let ru = UIText.of("ru")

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

    /// The plate's words stand on one line at the ordinary text size, so the block is no higher than without them.
    func testThePlateOverThePlacesNameHasTheRoomForItsWords() {
        for language in ["ru", "en"] {
            let text = UIText.of(language)
            for state in [text["polkaPiece.rhythm.alone.chip"], text["polkaPiece.chords.chip"]] {
                let block = PolkaPlaceBlock(place: .phrase(name: "Фраза 2", bars: "4.3–8"), spoken: "", clear: PolkaAction(title: "") {},
                                            panel: PolkaAction(title: "") {}, state: state, width: PolkaPlaceBlock.notesWidth)
                XCTAssertEqual(OfferedSize.of(block, width: nil).height, PolkaSize.reach, accuracy: 1, state)
            }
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
