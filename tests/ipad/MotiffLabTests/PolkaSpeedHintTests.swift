import XCTest

@testable import MotiffLab

/// The hint under the recording's speed slider (canvas R-05; answer 5 of 18.12): how the slider and the shelf's − and +
/// step, by the kit's step, and that the pitch stays. The notes' popover has none (B-65).
final class PolkaSpeedHintTests: XCTestCase {
    func off_testTheHintSaysTheKitsStepAndThatThePitchStays() {
        let text = UIText.of("ru")
        let step = text.percent(PolkaBehavior.speedStep)
        XCTAssertEqual(text.speedHint(adding: text["polkaRecording.speed.keepsPitch"]),
                       "Ползунок идёт шагами по \(step). Кнопки − и + на полке тоже меняют на \(step); если держать, шагают быстрее. "
                           + "Высота звука не меняется.")
    }
}
