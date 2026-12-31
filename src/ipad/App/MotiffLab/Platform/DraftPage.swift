import Foundation
import WebKit

// The draft's sheet (`Web/draft.js` over `Scripts/score/draft-sheet.ts`) as the app sees it, through one port, as `RollPage`
// is the falling notes': the functions the page offers (`window.draft`) and the messages it posts. The contract is
// `tests/contracts/draft-page.json` (tests/shared/draft-page-contract.test.mjs, DraftPageContractTests).

/// The functions of `window.draft`; the only place that names them.
enum DraftCommand: String, CaseIterable {
    case show, choose, position, passage, bare
}

/// What the sheet shows: the engraved notes and the rows over them, and the words the page writes (`draft-sheet.ts`, Sheet).
struct DraftSheetShown: Encodable, Equatable, Sendable {
    struct Row: Encodable, Equatable, Sendable {
        let variant: String
        /// Which of `notes` the row is in; the rows of the first stand under one another in time.
        let document: Int
        let staves: Int
        let lines: [String]
        let onsets: [DraftOnset]
        let bars: [DraftLanesAnswer.Bar]
        let differences: [DraftLanesAnswer.Difference]
        let title: String
        /// The title is the musician's own name.
        let own: Bool
        let detail: String
        let written: Bool
        /// What VoiceOver says of its «•••»; empty for what is written, which has none.
        let more: String
        /// The words of its card: its size, or that it stands in the piece.
        let size: String
        /// It cannot stand in the piece; `why`, in one phrase.
        let apart: Bool
        let why: String
        /// It stands in the piece now.
        let stands: Bool
        /// What VoiceOver says of the card, and of its button that puts back what is written; empty where there is none.
        let card: String
        let back: String
        let spoken: String
        let play: String
        let pause: String
    }

    let notes: [String]
    let rows: [Row]
    let open: String
    /// How much larger than usual the musician reads the words.
    let text: Double
}

/// Calls the functions of the draft's page, one typed method each. A call whose failure does not matter (the page is told
/// again on its next load) swallows it; only `show` throws.
@MainActor
final class DraftPage {
    /// Runs a function's body in the page and answers what it returns.
    typealias Run = @MainActor (_ script: String, _ arguments: [String: Any]) async throws -> Any?

    private let run: Run

    init(run: @escaping Run) {
        self.run = run
    }

    /// The page in the draft's web view, in the page's world.
    convenience init(_ webView: WKWebView) {
        self.init { script, arguments in
            try await webView.callAsyncJavaScript(script, arguments: arguments, contentWorld: .page)
        }
    }

    private func call(_ command: DraftCommand, _ argument: Any) async throws {
        let (script, arguments) = pageScript("draft", command.rawValue, argument)
        _ = try await run(script, arguments)
    }

    func show(_ sheet: DraftSheetShown) async throws {
        try await call(.show, JSONSerialization.jsonObject(with: JSONEncoder().encode(sheet)))
    }

    /// The row chosen and the one it is compared with, nil for none.
    func choose(_ variant: String, beside: String?) async {
        try? await call(.choose, ["variant": variant, "beside": beside ?? NSNull()] as [String: Any])
    }

    func position(_ place: RollPosition) async {
        try? await call(.position, Self.told(place))
    }

    private static func told(_ place: RollPosition) -> [String: Any] {
        ["tick": place.tick, "playing": place.playing, "at": place.at * 1000]
    }

    /// What sounds, round and round or `once`: its length in ticks, whose `turns` are when, and where it is `now` as it takes the place of
    /// what sounded before; nil while it is the same.
    func passage(end: Int, once: Bool, turns: [DraftTurn], now: RollPosition?) async {
        let told = turns.map { ["variant": $0.variant, "onset": $0.onset, "end": $0.end, "at": $0.at] as [String: Any] }
        try? await call(.passage, ["end": end, "once": once, "turns": told, "now": now.map(Self.told) ?? NSNull()] as [String: Any])
    }

    /// Whether the panels round the sheet are away.
    func bare(_ away: Bool) async {
        try? await call(.bare, away)
    }
}

/// What the musician does on the sheet (`draft-sheet.ts`, SheetPress); the page's first message, "ready", is no event.
enum DraftEvent: Equatable {
    /// Where a broken contract of the page goes (`RollEvent.broken`).
    static var broken: (String) -> Void = FacadeAnswer.loud

    enum Kind: String, CaseIterable {
        case play, choose, open, paper, more, put, takeOut
    }

    /// A try's «•••» and where it is on the sheet, for the menu to stand at it.
    struct More: Equatable {
        let variant: String
        let button: CGRect

        init(variant: String, button: CGRect) {
            (self.variant, self.button) = (variant, button)
        }

        /// The message's object; nil for one that is not of the contract.
        fileprivate init?(_ sent: Any?) {
            guard let sent = sent as? [String: Any], let variant = sent["variant"] as? String else { return nil }
            let sides = ["left", "top", "width", "height"].compactMap { (sent[$0] as? NSNumber)?.doubleValue }
            guard sides.count == 4 else { return nil }
            self.init(variant: variant, button: CGRect(x: sides[0], y: sides[1], width: sides[2], height: sides[3]))
        }
    }

    /// A row's round button, by the row's variant.
    case play(String)
    case choose(String)
    /// «Открыть в нотах».
    case open
    /// The chosen row, or the empty paper, touched.
    case paper
    case more(More)
    /// A try's card touched: the try, by its variant, is to stand in the piece, or to go from there.
    case put(String)
    case takeOut(String)

    /// The event of a message; one that is not of the contract is reported.
    init?(_ message: [String: Any]) {
        let kind = Kind.allCases.first { message[$0.rawValue] != nil }
        let variant = kind.flatMap { message[$0.rawValue] as? String }
        switch (kind, variant) {
        case (.play, let variant?): self = .play(variant)
        case (.choose, let variant?): self = .choose(variant)
        case (.put, let variant?): self = .put(variant)
        case (.takeOut, let variant?): self = .takeOut(variant)
        case (.open, _): self = .open
        case (.paper, _): self = .paper
        case (.more, _):
            guard let more = More(message["more"]) else { fallthrough }
            self = .more(more)
        default:
            Self.broken("the draft's page posted what the app does not know: \(message.keys.sorted())")
            return nil
        }
    }
}
