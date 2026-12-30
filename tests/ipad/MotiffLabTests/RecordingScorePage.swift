@testable import MotiffLab

/// The score's page as a test has it: it draws nothing, answers nothing but what the test gives (`answer`), and tells what it was asked.
@MainActor
final class RecordingScorePage: ScorePage {
    var called: ((PageCommand, Any?) -> Void)?
    var answer: Any?

    func run(_ command: PageCommand, _ argument: Any?) async throws -> Any? {
        called?(command, argument)
        return answer
    }

    func post(_ command: PageCommand, _ argument: Any) {
        called?(command, argument)
    }
}
