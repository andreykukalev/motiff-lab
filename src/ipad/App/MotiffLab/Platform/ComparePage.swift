import Foundation
import WebKit

// The page of two places one under the other (`Web/compare.js` over `Scripts/score/compare-sheet.ts`) as the app sees it, through one
// port, as `DraftPage` is the draft's: the functions the page offers (`window.compare`) and the messages it posts. The contract is
// `tests/contracts/compare-page.json` (tests/shared/compare-page-contract.test.mjs, ComparePageContractTests).

/// The functions of `window.compare`; the only place that names them.
enum CompareCommand: String, CaseIterable {
    case show, sound, bare
}

/// What the page shows: both rows engraved as one line, and what is written round them (`compare-sheet.ts`, Compared).
struct CompareShown: Encodable, Equatable, Sendable {
    struct Row: Encodable, Equatable, Sendable {
        let number: String
        /// The name the musician gave it; empty for none.
        let name: String
        let address: String
        let spoken: String
        let play: String
        let pause: String
    }

    /// A pair of bars' numbers; empty for a row that has no bar there.
    struct Bar: Encodable, Equatable, Sendable {
        let first: String
        let second: String
    }

    struct Difference: Encodable, Equatable, Sendable {
        let from: Int
        let to: Int
        let lines: [String]
        let spoken: String
        let notes: [String]
    }

    struct Fold: Encodable, Equatable, Sendable {
        let from: Int
        let to: Int
        let first: String
        let second: String
        let word: String
        let spoken: String
    }

    let notes: String
    /// What is common and what differs is marked; false where the two have too little in common, or other meters.
    let compared: Bool
    let rows: [Row]
    let bars: [Bar]
    let differences: [Difference]
    let folds: [Fold]
    /// How much larger than usual the musician reads the words.
    let text: Double
}

/// What sounds of two places: a row, or a difference, by its index.
struct CompareSounding: Equatable {
    var row: Int?
    var difference: Int?
}

/// Calls the functions of the page, one typed method each. A call whose failure does not matter (the page is told again on its next
/// load) swallows it; only `show` throws.
@MainActor
final class ComparePage {
    private let run: DraftPage.Run

    init(run: @escaping DraftPage.Run) {
        self.run = run
    }

    /// The page in its web view, in the page's world.
    convenience init(_ webView: WKWebView) {
        self.init { script, arguments in
            try await webView.callAsyncJavaScript(script, arguments: arguments, contentWorld: .page)
        }
    }

    private func call(_ command: CompareCommand, _ argument: Any) async throws {
        let (script, arguments) = pageScript("compare", command.rawValue, argument)
        _ = try await run(script, arguments)
    }

    func show(_ places: CompareShown) async throws {
        try await call(.show, JSONSerialization.jsonObject(with: JSONEncoder().encode(places)))
    }

    func sound(_ sounding: CompareSounding) async {
        try? await call(.sound, ["row": sounding.row ?? NSNull(), "difference": sounding.difference ?? NSNull()] as [String: Any])
    }

    /// Whether the panels round the places are away.
    func bare(_ away: Bool) async {
        try? await call(.bare, away)
    }
}

/// What the musician does on the page (`compare-sheet.ts`, ComparePress); the page's first message, "ready", is no event.
enum CompareEvent: Equatable {
    /// Where a broken contract of the page goes (`DraftEvent.broken`).
    static var broken: (String) -> Void = FacadeAnswer.loud

    enum Kind: String, CaseIterable {
        case play, difference, pause, paper
    }

    /// A row's round button, by the row's index.
    case play(Int)
    /// A frame touched, by the difference's index.
    case difference(Int)
    /// The row or the frame that sounds.
    case pause
    /// The empty paper touched.
    case paper

    /// The event of a message; one that is not of the contract is reported.
    init?(_ message: [String: Any]) {
        let kind = Kind.allCases.first { message[$0.rawValue] != nil }
        switch (kind, kind.flatMap { (message[$0.rawValue] as? NSNumber)?.intValue }) {
        case (.play, let row?): self = .play(row)
        case (.difference, let index?): self = .difference(index)
        case (.pause, _): self = .pause
        case (.paper, _): self = .paper
        default:
            Self.broken("the compared places' page posted what the app does not know: \(message.keys.sorted())")
            return nil
        }
    }
}
