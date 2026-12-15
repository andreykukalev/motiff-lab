@testable import MotiffLab

/// The score's page as a test has it: it draws nothing, answers nothing, and tells what it was asked.
@MainActor
final class RecordingScorePage: ScorePage {
    var called: ((PageCommand, Any?) -> Void)?

    func run(_ command: PageCommand, _ argument: Any?) async throws -> Any? {
        called?(command, argument)
        return nil
    }

    func post(_ command: PageCommand, _ argument: Any) {
        called?(command, argument)
    }
}
