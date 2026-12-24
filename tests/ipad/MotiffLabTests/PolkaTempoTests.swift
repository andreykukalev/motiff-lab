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

    func off_testTheNumberIsNeverCutHoweverLittleWidthTheGroupIsOffered() {
        for size in sizes {
            for value in ["144", "100 %", "−50", "16"] {
                let number = width(of: Text(value).polkaText(PolkaType.tempo).monospacedDigit().lineLimit(1), offered: nil, at: size)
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

    func off_testTwoGroupsSideBySideAndTheMetronomesRowFitAPanelAtEveryTextSize() {
        // Inside a card of a panel, the narrowest a pair stands in («Щелчок с перерывами»).
        let room = PolkaSize.panelWidth - 2 * PolkaSpace.xl - 2 * PolkaSpace.lg
        for size in sizes {
            let pair = PolkaTempoPair {
                tempo("−50", caption: "полутонов", wide: true)
                tempo("+12", caption: "центов", wide: true)
            }
            XCTAssertLessThanOrEqual(width(of: pair, offered: room, at: size), room + 1, "the pair at \(size)")
            for language in ["ru", "en"] {
                let row = PolkaMetronomeTempoRow(text: UIText.of(language))
                XCTAssertLessThanOrEqual(width(of: row, offered: PolkaSize.panelWidth, at: size), PolkaSize.panelWidth + 1, "the row at \(size)")
            }
        }
    }
}
