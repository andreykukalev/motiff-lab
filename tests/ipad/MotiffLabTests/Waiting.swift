import XCTest

@testable import MotiffLab

extension XCTestCase {
    /// Waits on the main actor for `done`, checked every 10 ms, at most `seconds`; the test then asserts what it waited
    /// for, so a wait that runs out fails there.
    @MainActor
    func until(_ seconds: Double = 5, _ done: @escaping () -> Bool) async {
        let end = Date().addingTimeInterval(seconds)
        while !done() && Date() < end {
            try? await Task.sleep(for: .milliseconds(10))
        }
    }

    /// A layer of the marks hidden by this iPad's settings over an open score, until the test ends.
    @MainActor
    func hideInSettings(_ layer: String, of score: ScoreController) async {
        addTeardownBlock { await DeviceSettings.shared.update(["set": ["id": "layers.\(layer)", "value": "on"]]) }
        DeviceSettings.shared.set("layers.\(layer)", "off")
        await until { score.marksModel.hiddenLayers.contains(layer) }
        XCTAssertTrue(score.marksModel.hiddenLayers.contains(layer))
    }
}
