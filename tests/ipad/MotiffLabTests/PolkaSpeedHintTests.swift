import XCTest

@testable import MotiffLab

/// The hint under the speed's slider (canvas R-05; answer 5 of 18.12): how the slider and the shelf's − and + step, by the
/// kit's step, on the notes' screen and the recording's, which adds that the pitch stays.
final class PolkaSpeedHintTests: XCTestCase {
    func testTheHintSaysTheKitsStepOnBothScreens() {
        let text = UIText.of("ru")
        let step = text.percent(PolkaBehavior.speedStep)
        XCTAssertEqual(text.speedHint(adding: nil),
                       "Ползунок идёт шагами по \(step). Кнопки − и + на полке тоже меняют на \(step); если держать, шагают быстрее.")
        XCTAssertTrue(text.speedHint(adding: text["polkaRecording.speed.keepsPitch"]).hasSuffix("быстрее. Высота звука не меняется."),
                      "the recording's line after R-05's")
    }
}
