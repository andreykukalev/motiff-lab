import XCTest

@testable import MotiffLab

/// A test case that decodes the facade's kept answers (FacadeAnswerFixturesTests, PhraseAnswerFixturesTests,
/// RhythmAnswerFixturesTests): what a
/// decode reports broken is gathered in `reported` instead of stopping the run, and the loud report is put back after.
class FacadeFixturesCase: XCTestCase {
    private(set) var reported: [String] = []

    override func setUp() {
        FacadeAnswer.broken = { [weak self] in self?.reported.append($0) }
    }

    override func tearDown() {
        FacadeAnswer.broken = FacadeAnswer.loud
    }
}
