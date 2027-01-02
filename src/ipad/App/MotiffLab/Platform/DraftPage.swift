import Foundation
import WebKit

// The draft's sheet (`Web/draft.js` over `Scripts/score/draft-sheet.ts`) as the app sees it, through one port, as `RollPage`
// is the falling notes': the functions the page offers (`window.draft`) and the messages it posts. The contract is
// `tests/contracts/draft-page.json` (tests/shared/draft-page-contract.test.mjs, DraftPageContractTests).

/// The functions of `window.draft`; the only place that names them.
enum DraftCommand: String, CaseIterable {
    case show, choose, position, passage, listen, bare, bars
}

/// What the sheet shows: the engraved notes and the rows over them, and the words the page writes (`draft-sheet.ts`, Sheet).
struct DraftSheetShown: Encodable, Equatable, Sendable {
    struct Row: Encodable, Equatable, Sendable {
        let variant: String
        /// Which of `notes` the row is in; the rows of the first stand under one another in time.
        let document: Int
        let lines: [String]
        let onsets: [DraftOnset]
        let bars: [DraftLanesAnswer.Bar]
        /// The ids of the notes changed by hand, whose heads are marked while they are changed (`DraftSheetShown.editing`).
        let edited: [String]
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
        /// Not in the draft yet.
        let offer: Bool
        /// The assistant's words before the name; empty for any other.
        let asked: String
        /// Recognised in a recording.
        let heard: Bool
        /// An accompaniment's chords, one a bar; empty for any other row.
        let chords: [Chord]
    }

    /// A bar's chord over it (`draft-chords.ts`, ChordSign).
    struct Chord: Encodable, Equatable, Sendable {
        let sign: String
        let silent: Bool
        let spoken: String
    }

    /// The recording beside (`draft-beside.ts`, BesideRow), its times in ms.
    struct Beside: Encodable, Equatable, Sendable {
        struct Views: Encodable, Equatable, Sendable {
            let name: String
            let sound: String
            let notes: String
        }

        struct Stretch: Encodable, Equatable, Sendable {
            let from: Int
            let to: Int
        }

        struct Edges: Encodable, Equatable, Sendable {
            let from: String
            let to: String
            let earlier: String
            let later: String
        }

        let title: String
        let detail: String
        let spoken: String
        let play: String
        let pause: String
        let notes: Bool
        let views: Views
        let pro: String
        let open: String
        let pick: String
        let wave: [Double]
        let shown: Stretch
        let stretch: Stretch?
        let edges: Edges

        private enum CodingKeys: String, CodingKey { case title, detail, spoken, play, pause, notes, views, pro, open, pick, wave, shown, stretch, edges }

        /// The page reads null for no stretch, not a field left out.
        func encode(to encoder: any Encoder) throws {
            var fields = encoder.container(keyedBy: CodingKeys.self)
            try fields.encode(title, forKey: .title)
            try fields.encode(detail, forKey: .detail)
            try fields.encode(spoken, forKey: .spoken)
            try fields.encode(play, forKey: .play)
            try fields.encode(pause, forKey: .pause)
            try fields.encode(notes, forKey: .notes)
            try fields.encode(views, forKey: .views)
            try fields.encode(pro, forKey: .pro)
            try fields.encode(open, forKey: .open)
            try fields.encode(pick, forKey: .pick)
            try fields.encode(wave, forKey: .wave)
            try fields.encode(shown, forKey: .shown)
            try fields.encode(stretch, forKey: .stretch)
            try fields.encode(edges, forKey: .edges)
        }
    }

    let notes: [String]
    let rows: [Row]
    let beside: Beside?
    let open: String
    /// The row whose notes are changed by hand on the lanes under the sheet: it stands alone, without its name; empty when none is.
    let editing: String
    /// How much larger than usual the musician reads the words.
    let text: Double

    private enum CodingKeys: String, CodingKey { case notes, rows, beside, open, editing, text }

    /// The page reads null for no recording beside, not a field left out.
    func encode(to encoder: any Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(notes, forKey: .notes)
        try fields.encode(rows, forKey: .rows)
        try fields.encode(beside, forKey: .beside)
        try fields.encode(open, forKey: .open)
        try fields.encode(editing, forKey: .editing)
        try fields.encode(text, forKey: .text)
    }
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

    @discardableResult
    private func call(_ command: DraftCommand, _ argument: Any? = nil) async throws -> Any? {
        let (script, arguments) = pageScript("draft", command.rawValue, argument)
        return try await run(script, arguments)
    }

    func show(_ sheet: DraftSheetShown) async throws {
        try await call(.show, JSONSerialization.jsonObject(with: JSONEncoder().encode(sheet)))
    }

    /// The row chosen and the one it is compared with, nil for none.
    func choose(_ variant: String, beside: String?) async {
        _ = try? await call(.choose, ["variant": variant, "beside": beside ?? NSNull()] as [String: Any])
    }

    func position(_ place: RollPosition) async {
        _ = try? await call(.position, Self.told(place))
    }

    /// Where the sound of the recording beside is, its ticks milliseconds. Told as often as `listening` while it plays: between two words the
    /// page's clock goes on by itself.
    func listen(_ place: RollPosition) async {
        _ = try? await call(.listen, Self.told(place))
    }

    static let listening = Duration.milliseconds(50)

    private static func told(_ place: RollPosition) -> [String: Any] {
        ["tick": place.tick, "playing": place.playing, "at": place.at * 1000]
    }

    /// What sounds, round and round or `once`: its length in ticks, whose `turns` are when, and where it is `now` as it takes the place of
    /// what sounded before; nil while it is the same.
    func passage(end: Int, once: Bool, turns: [DraftTurn], now: RollPosition?) async {
        let told = turns.map { ["variant": $0.variant, "onset": $0.onset, "end": $0.end, "at": $0.at] as [String: Any] }
        _ = try? await call(.passage, ["end": end, "once": once, "turns": told, "now": now.map(Self.told) ?? NSNull()] as [String: Any])
    }

    /// Whether the panels round the sheet are away.
    func bare(_ away: Bool) async {
        _ = try? await call(.bare, away)
    }

    /// The bars of the first row as they are seen in the web view, by the ticks of the draft (`draft-sheet.ts`, BarSeen); none before it shows rows.
    func bars() async -> [[String: Any]] {
        (try? await call(.bars)) as? [[String: Any]] ?? []
    }
}

/// What the musician does on the sheet (`draft-sheet.ts`, SheetPress); the page's first message, "ready", is no event.
enum DraftEvent: Equatable {
    /// Where a broken contract of the page goes (`RollEvent.broken`).
    static var broken: (String) -> Void = FacadeAnswer.loud

    enum Kind: String, CaseIterable {
        case play, pause, choose, open, paper, more, put, takeOut, chord, beside, stretch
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
            guard let sent = sent as? [String: Any], let variant = sent["variant"] as? String, let button = DraftEvent.button(sent) else { return nil }
            self.init(variant: variant, button: button)
        }
    }

    /// The chord of a bar of a try's accompaniment, the bars from 0, and where it is on the sheet.
    struct Chord: Equatable {
        let variant: String
        let bar: Int
        let button: CGRect
    }

    /// A button of the row of the recording beside.
    enum Beside: String {
        case play, sound, notes, open, pick
    }

    private static func button(_ sent: [String: Any]) -> CGRect? {
        let sides = ["left", "top", "width", "height"].compactMap { (sent[$0] as? NSNumber)?.doubleValue }
        return sides.count == 4 ? CGRect(x: sides[0], y: sides[1], width: sides[2], height: sides[3]) : nil
    }

    /// A chord, a stretch or a press of the recording's row in a message; nil for one that is not of the contract.
    private static func placed(_ kind: Kind, _ sent: Any?) -> DraftEvent? {
        if kind == .beside { return (sent as? String).flatMap(Beside.init).map(DraftEvent.beside) }
        guard let sent = sent as? [String: Any] else { return nil }
        func whole(_ field: String) -> Int? { (sent[field] as? NSNumber)?.intValue }
        if kind == .stretch { return whole("from").flatMap { from in whole("to").map { .stretch(from: from, to: $0) } } }
        guard let variant = sent["variant"] as? String, let bar = whole("bar"), let button = button(sent) else { return nil }
        return .chord(Chord(variant: variant, bar: bar, button: button))
    }

    /// A row's round button, by the row's variant.
    case play(String)
    /// The button of the row that sounds.
    case pause
    case choose(String)
    /// «Открыть в нотах».
    case open
    /// The chosen row, or the empty paper, touched.
    case paper
    case more(More)
    /// A try's card touched: the try, by its variant, is to stand in the piece, or to go from there.
    case put(String)
    case takeOut(String)
    case chord(Chord)
    case beside(Beside)
    /// The musician moved an edge of the recording's stretch, in ms.
    case stretch(from: Int, to: Int)

    /// The event of a message; one that is not of the contract is reported.
    init?(_ message: [String: Any]) {
        let kind = Kind.allCases.first { message[$0.rawValue] != nil }
        let variant = kind.flatMap { message[$0.rawValue] as? String }
        switch (kind, variant) {
        case (.play, let variant?): self = .play(variant)
        case (.choose, let variant?): self = .choose(variant)
        case (.put, let variant?): self = .put(variant)
        case (.takeOut, let variant?): self = .takeOut(variant)
        case (.pause, _): self = .pause
        case (.open, _): self = .open
        case (.paper, _): self = .paper
        case (.more, _):
            guard let more = More(message["more"]) else { fallthrough }
            self = .more(more)
        case (.chord?, _), (.stretch?, _), (.beside?, _):
            guard let kind, let placed = Self.placed(kind, message[kind.rawValue]) else { fallthrough }
            self = placed
        default:
            Self.broken("the draft's page posted what the app does not know: \(message.keys.sorted())")
            return nil
        }
    }
}
