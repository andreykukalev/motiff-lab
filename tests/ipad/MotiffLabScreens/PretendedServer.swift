import XCTest

/// The Motiff Lab API as a journey pretends it, with «Анна» signed in to it (`-ml-screens-server`, ScreensServer of a
/// Debug build): what the assistant answers, turn by turn, taken from the contract the app's own tests read
/// (tests/contracts/assistant-answers.json) and what the journey says it asks the app to do. Nothing reaches a network.
@MainActor
struct PretendedServer {
    typealias Reply = [String: Any]

    static let player = "Анна"
    private var turns: [Reply] = []
    private let cases: [[String: Any]]

    init() throws {
        let file = try XCTUnwrap(Bundle(for: PolkaAssistantUITests.self).url(forResource: "assistant-answers", withExtension: "json"))
        let contract = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        cases = try XCTUnwrap(contract["cases"] as? [[String: Any]])
    }

    /// The launch's arguments that put it in the API's place.
    func arguments() throws -> [String] {
        let said = try JSONSerialization.data(withJSONObject: ["player": Self.player, "turns": turns] as [String: Any])
        return ["-ml-screens-server", String(decoding: said, as: UTF8.self)]
    }

    /// The question of the contract's case `id`.
    func question(_ id: String) throws -> String {
        let asked = try one(id)["question"] as? String
        return try XCTUnwrap(asked)
    }

    /// The next turn: the case's whole answer.
    mutating func answers(_ id: String) throws {
        turns.append(["events": [try reply(id)]])
    }

    /// The next turn: the first `parts` parts of the case's answer, and a while after them the whole.
    mutating func begins(_ id: String, parts count: Int) throws {
        var begun = try reply(id)
        var answer = try XCTUnwrap(begun["answer"] as? Reply)
        answer["parts"] = try XCTUnwrap(answer["parts"] as? [Any]).prefix(count).map { $0 }
        begun["answer"] = answer
        begun["kind"] = "answering"
        turns.append(["events": [begun], "then": [try reply(id)]])
    }

    /// The next turn: the model asks the app for `calls`, each a tool's name and its arguments.
    mutating func asks(_ calls: [(tool: String, arguments: Reply)]) {
        let named = calls.enumerated().map { ["id": "c\($0.offset + 1)", "name": $0.element.tool, "arguments": $0.element.arguments] as Reply }
        turns.append(["events": [["kind": "toolCalls", "entry": ["kind": "toolCalls", "calls": named] as Reply] as Reply]])
    }

    private func one(_ id: String) throws -> Reply {
        try XCTUnwrap(cases.first { $0["id"] as? String == id }, "the contract has no case \(id)")
    }

    private func reply(_ id: String) throws -> Reply {
        let given = try one(id)["reply"] as? Reply
        return try XCTUnwrap(given)
    }
}
