import SwiftUI
import XCTest

@testable import MotiffLab

/// The room «−, число, +» takes (PolkaTempo; E-metro-11): the number is never cut, however little width the group is
/// offered, and the rows and pairs it stands in still fit a panel at the largest text.
@MainActor
final class PolkaTempoTests: XCTestCase {
    private let sizes: [DynamicTypeSize] = [.large, .xxxLarge, .accessibility1, .accessibility5]

    private func width(of view: some View, offered: CGFloat?, at size: DynamicTypeSize) -> CGFloat {
        OfferedSize.of(view, width: offered, at: size).width
    }

    private func tempo(_ value: String, caption: String? = nil, wide: Bool) -> PolkaTempo {
        PolkaTempo(value: value, caption: caption, name: "", slower: PolkaAction(title: "") {}, faster: PolkaAction(title: "") {}, wide: wide)
    }

    func testTheNumberIsNeverCutHoweverLittleWidthTheGroupIsOffered() {
        for size in sizes {
            for value in ["144", "100 %", "−50", "16"] {
                let number = width(of: Text(value).polkaText(PolkaTempoLook.panel.number).monospacedDigit().lineLimit(1), offered: nil, at: size)
                XCTAssertGreaterThan(number, 0)
                let least = number + 2 * PolkaSize.touchMin
                XCTAssertGreaterThanOrEqual(width(of: tempo(value, wide: false), offered: 60, at: size), least + 2 * PolkaSpace.sm - 1,
                                            "\(value) at \(size)")
                for caption in [nil, "полутонов"] {
                    XCTAssertGreaterThanOrEqual(width(of: tempo(value, caption: caption, wide: true), offered: 60, at: size), least - 1,
                                                "\(value) over \(caption ?? "nothing") at \(size)")
                }
            }
        }
    }

    /// On the shelf «− ♪ = 101 +» is as wide whatever the number is, so nothing beside it moves, and as high as its targets.
    func testTheShelfsTempoIsOfOneSizeWhateverItReads() {
        for (value, caption) in [("♪ = 101", "(0.7×)"), ("♩. = 60", "до 60"), ("♩ ≈ 180", "(1.25×)"), ("0.72×", nil)] as [(String, String?)] {
            let shelf = PolkaTempo(value: value, caption: caption, marked: PolkaTempoMark.line(value, PolkaTempoLook.shelf.number), captionIcon: .stopwatch,
                                   name: "", slower: PolkaAction(title: "") {}, faster: PolkaAction(title: "") {}, look: .shelf)
            let size = OfferedSize.of(shelf, width: nil, at: .large)
            XCTAssertEqual(size.width, PolkaSize.shelfTempo + 2 * PolkaSize.shelfTempoStep, accuracy: 1, value)
            XCTAssertEqual(size.height, PolkaSize.reach, accuracy: 1, value)
        }
    }

    /// At the end of a row of a card (B-30) it is as wide as drawn, and in the largest text it still fits the narrow panel's card.
    func testAStepperInACardFitsItsRowAtEveryTextSize() {
        let room = PolkaSize.panelWidthNarrow - 2 * PolkaSpace.xl - 2 * PolkaSpace.md
        for value in ["0", "−2", "+12"] {
            let card = PolkaTempo(value: value, caption: nil, name: "", slower: PolkaAction(title: "") {}, faster: PolkaAction(title: "") {}, look: .card)
            XCTAssertEqual(width(of: card, offered: nil, at: .large), PolkaTempoMeasure.cardNumber + 2 * PolkaTempoMeasure.cardStep, accuracy: 1, value)
            for size in sizes { XCTAssertLessThanOrEqual(width(of: card, offered: nil, at: size), room + 1, "\(value) at \(size)") }
        }
    }

    func testTwoGroupsSideBySideAndTheMetronomesTemposFitAPanelAtEveryTextSize() {
        // Inside a card of a panel, the narrowest a pair stands in («Щелчок с перерывами»).
        let room = PolkaSize.panelWidth - 2 * PolkaSpace.xl - 2 * PolkaSpace.lg
        for size in sizes {
            let pair = PolkaTempoPair {
                tempo("−50", caption: "полутонов", wide: true)
                tempo("+12", caption: "центов", wide: true)
            }
            XCTAssertLessThanOrEqual(width(of: pair, offered: room, at: size), room + 1, "the pair at \(size)")
            for language in ["ru", "en"] {
                let row = PolkaMetronomeTempo(text: UIText.of(language))
                XCTAssertLessThanOrEqual(width(of: row, offered: PolkaSize.panelWidth, at: size), PolkaSize.panelWidth + 1, "the tempos at \(size)")
            }
        }
    }
}
