@testable import MotiffLab

/// A page of the score that has drawn the bars given (`frames`' answer), and counts how often it is asked for them.
@MainActor
final class DrawnScorePage: ScorePage {
    var bars: [[String: Any]] = []
    private(set) var asked = 0

    func run(_ command: PageCommand, _ argument: Any?) async throws -> Any? {
        guard command == .frames else { return nil }
        asked += 1
        return bars
    }

    func post(_ command: PageCommand, _ argument: Any) {}
}
