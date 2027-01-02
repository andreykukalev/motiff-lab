import CoreGraphics
import UIKit
import WebKit

// The score's web page (`Web/score.html`, `Scripts/score/ipad-page`) as the app sees it, through one port (decision
// record 0031, step 2): the functions the page offers (`window.motiff`) and the messages it posts. The two lists are the
// contract, kept in `tests/contracts/score-page.json` and checked against the page and its types
// (`Scripts/score/page-contract.ts`) by a node test and against this file by `ScorePageContractTests`, so a function or a
// message renamed on one side fails both suites, not the page on the iPad.

/// The functions of `window.motiff`; the only place that names them.
enum PageCommand: String, CaseIterable {
    case show, layout, anchor, rub, rubEnd, input, draw, frames, inView, select, menuSize, menuMoved
    case menuClosed, pen, beats, inset, highlight, bookmarks, clearLeft, outline, excerptPicture, showPage, showTick
    case firstTickOn, placeAt, lineAt, standAt, reveal, showStep, notes, checks, performance, phraseMarks, labelMarks, moveLabel, lead, layers, playing, returnToPlayhead
    case mode, playheads, writing, pressSign, onPaper, barAt, markForgotten, pageView, fallLines, fallHold, leave, arrive, arriveLines, turn, showEnd, concert, notesOnly, guitar, fingering, inkHidden, closed, count, differs
    case noteNames, signs, signFrame, placeOffer, showStretch, byHand, wholeLine, onlyWholeLines
    case chords, trace, asked, tries, wholePicture, strokeShown, touched
}

/// Calls the page's functions. `run` waits for the answer; `post` does not (the playhead, many times a second).
@MainActor
protocol ScorePage: AnyObject {
    func run(_ command: PageCommand, _ argument: Any?) async throws -> Any?
    func post(_ command: PageCommand, _ argument: Any)
}

extension ScorePage {
    @discardableResult
    func call(_ command: PageCommand, _ argument: Any) async throws -> Any? {
        try await run(command, argument)
    }

    @discardableResult
    func call(_ command: PageCommand) async throws -> Any? {
        try await run(command, nil)
    }

    /// A call whose answer and failure do not matter: the page draws what it was sent, or it is not there yet.
    func send(_ command: PageCommand, _ argument: Any) async {
        _ = try? await run(command, argument)
    }

    func send(_ command: PageCommand) async {
        _ = try? await run(command, nil)
    }
}

/// The page in the score's web view.
@MainActor
final class WebScorePage: ScorePage {
    private weak var webView: WKWebView?

    init(_ webView: WKWebView) {
        self.webView = webView
    }

    func run(_ command: PageCommand, _ argument: Any?) async throws -> Any? {
        guard let webView else { return nil }
        let (script, arguments) = Self.script(command, argument)
        return try await webView.callAsyncJavaScript(script, arguments: arguments, contentWorld: .page)
    }

    func post(_ command: PageCommand, _ argument: Any) {
        let (script, arguments) = Self.script(command, argument)
        webView?.callAsyncJavaScript(script, arguments: arguments, in: nil, in: .page, completionHandler: nil)
    }

    nonisolated static func script(_ command: PageCommand, _ argument: Any?) -> (String, [String: Any]) {
        pageScript("motiff", command.rawValue, argument)
    }
}

/// A call of a page's function (`object.function`) as a function's body for `callAsyncJavaScript`, with its one argument,
/// if any, passed as `argument`: the score's port and the roll's (`RollPage`) build their calls so.
func pageScript(_ object: String, _ function: String, _ argument: Any?) -> (String, [String: Any]) {
    guard let argument else { return ("return \(object).\(function)()", [:]) }
    return ("return \(object).\(function)(argument)", ["argument": argument])
}

/// A picture the page answered (`outline`'s pages, `excerptPicture`): a PNG as a data URL, at `scale` pixels to a point;
/// nil for anything else.
func pagePicture(_ answer: Any?, scale: CGFloat = 1) -> UIImage? {
    (answer as? String)
        .flatMap { $0.split(separator: ",", maxSplits: 1).last }
        .flatMap { Data(base64Encoded: String($0)) }
        .flatMap { UIImage(data: $0, scale: scale) }
}

/// What the page posts, each kind decoded in one place. A message carries one kind, a mark whose card opens at it
/// (`performanceBar`, `tabNote`, `chordName`) with its place (and a приём's number or a seam's diamond its key).
enum PageEvent {
    /// The keys of the page's messages; the contract's list.
    enum Kind: String, CaseIterable {
        case pages, laid, sheet, fall, menu, chosen, cleared, picked, zoomSelection, bar
        case noteMarker, handles, playheadAway, checkFlag, unreadPage, differBar, performanceBar, phraseMark, partMark, placeMark, labelMark, labelSpots, labelMoved
        case phraseBoundary, phraseMoved
        case place, heads, drag, blank, standingTry, eyeOpened, edgeTouched
        case coloured, tabNote, chordName, finger, sign, markMoved, markAway, ahead
    }

    /// The pages in view; `end`: a turn forward has nowhere to go.
    case pages(first: Int, last: Int, count: Int, end: Bool = false)
    /// The bars were laid out: where they are is to be read again (`DrawnPlaces.layouts`).
    case laid
    /// What of the piece shows is another stretch now, by a scroll, a turn or a zoom.
    case sheet(SheetInView.Shown)
    /// Over the falling notes: where the line scrolled to begins while the cursor is out of sight; nil while it is not.
    case fall(Double?)
    case menu(CGPoint?)
    /// A span the selection rule chose: by bars, by beats (`beats`) or by places on the notes (`places`).
    case chosen([String: Any], start: Double, end: Double)
    case cleared(gesture: String?)
    case picked(id: String, [String: Any])
    case zoomSelection([String: Any]?)
    case bar(start: Double, end: Double)
    case noteMarker(String)
    case handles([CGPoint])
    case playheadAway(Double)
    /// The number of a bar in doubt touched, and the button of a page of the PDF not read (page-doubts.ts, page-unread.ts).
    case checkFlag(Int)
    case unreadPage(Int)
    /// A bar's mark «сыграл иначе» touched (2.0 stage 3, page-differs.ts): the bar's printed number.
    case differBar(Int)
    /// A label over a bar tapped: its bar, and where it is: its bottom left and its top (`top`, v1.4 a-1, for a card opened
    /// above it; nil where the page did not tell it), as for each mark below.
    case performanceBar(Int, left: Double, bottom: Double, top: Double? = nil)
    /// A draft's приём number tapped (v1.1): a `performanceBar` message with the number's key, and where the number is.
    case techniqueNumber(String, left: Double, bottom: Double, top: Double? = nil)
    /// A draft's seam diamond tapped (v1.1): a `performanceBar` message with the seam's key, and where the diamond is.
    case seamDiamond(String, left: Double, bottom: Double, top: Double? = nil)
    /// A draft's anchor mark tapped (v1.2): a `performanceBar` message with the anchor's key, and where the mark is.
    case anchorMark(String, left: Double, bottom: Double, top: Double? = nil)
    /// A phrase's number tapped on the score (kit «Полка», «Знак своей фразы»): which phrase, from 1.
    case phraseMark(Int)
    /// A part's letter tapped on the score («Части фразы»): its phrase's number and the part's place in it, from 0.
    case partMark(phrase: Int, part: Int)
    /// The name of a place that is no phrase tapped over its start («Имя места»): the place, in ticks.
    case placeMark(Range<Double>)
    /// The sign of a place's labels of приёмы tapped (kit «Полка», «Метки приёмов»): the place, in ticks, and where the
    /// sign is, in the web view's points.
    case labelMark(Range<Double>, at: CGRect)
    /// Where the page drew the labelled places' signs, each drawing anew.
    case labelSpots([LabelSpot])
    /// A labelled place led to other bars, or its sign within its own; or its new bar tapped (page-label-carry.ts).
    case labelMoved(LabelMoved)
    /// A tap of the pencil's boundary tool (canvas B-17): a boundary to set at a tick, or (`remove`) the one there to
    /// take away.
    case phraseBoundary(at: Double, remove: Bool)
    /// A boundary dragged with the pencil's tool and let go: the tick it stood at and the tick it goes to.
    case phraseMoved(from: Double, to: Double)
    case place(start: Double, end: Double)
    case heads([HeadGrip])
    case drag(PlayheadGesture)
    case blank
    /// The plate of a try that stands in the piece touched, by where the try starts; `back`, its button that puts back what is written (page-tries.ts).
    case standingTry(at: Double, back: Bool)
    /// A gesture that chooses a place opened the eye of the top bar (page-notes-only.ts).
    case eyeOpened
    /// A finger touched an edge of the place, or an edge is moved now (4.11.9).
    case edgeTouched
    /// The bars the stylus filled (finding 31, page-colouring.ts); the selection stays.
    case coloured(start: Double, end: Double)
    /// A guitar version's tablature note tapped (v1.9 и-3): the piece's note it stands for, and where it is, for its card.
    case tabNote(String, left: Double, bottom: Double, top: Double? = nil)
    /// A guitar version's chord name tapped: its place among the answer's chords, and where it is, for its card.
    case chordName(Int, left: Double, bottom: Double, top: Double? = nil)
    /// A digit of the fingering tapped, or a notehead while the page takes them (v1.10): the note's id, and where it is,
    /// for the 1–5 pad.
    case finger(String, left: Double, bottom: Double, top: Double? = nil)
    /// A sign listed in «Знаки» touched in the notes (page-signs.ts): its place in the list, and the tick of the bar it stands in.
    case sign(Int, tick: Double)
    /// The mark a card shows at (a `performanceBar`, a `tabNote` or a `chordName`) moved on the page, a scroll or a new layout: where
    /// its bottom left is now (r-1), and its top (v1.4 a-1).
    case markMoved(CGPoint, top: Double? = nil)
    /// That mark left the visible part of the page (playback turned the page, a scroll): its card closes (v1.4 a-1,
    /// answer 14); the page no longer follows it.
    case markAway
    /// The next page's top half shown over the page («Половина страницы заранее», v1.7 e-5), in the document's pixels; nil
    /// once it is gone. No stroke begins there (ScoreController, InkInput.refuses).
    case ahead(CGRect?)

    /// How high the mark is whose place the event tells (a mark tapped for its card, or moved), in the web view's points,
    /// for a card opened above it (v1.4 a-1); nil for any other event, or a place told without its top.
    var markHeight: Double? {
        switch self {
        case let .performanceBar(_, _, bottom, top), let .techniqueNumber(_, _, bottom, top), let .seamDiamond(_, _, bottom, top),
             let .anchorMark(_, _, bottom, top), let .tabNote(_, _, bottom, top),
             let .chordName(_, _, bottom, top), let .finger(_, _, bottom, top):
            return top.map { max(0, bottom - $0) }
        case let .markMoved(point, top):
            return top.map { max(0, Double(point.y) - $0) }
        default:
            return nil
        }
    }

    /// The events of one message, in the order of `Kind`; what does not decode is left out.
    static func events(in message: [String: Any]) -> [PageEvent] {
        Kind.allCases.compactMap { kind in message.keys.contains(kind.rawValue) ? event(kind, message) : nil }
    }

    private static func event(_ kind: Kind, _ message: [String: Any]) -> PageEvent? {
        selectionEvent(kind, message[kind.rawValue]) ?? tapEvent(kind, message[kind.rawValue]) ?? placeEvent(kind, message[kind.rawValue]) ?? labelEvent(kind, message[kind.rawValue])
            ?? markEvent(kind, message[kind.rawValue], message) ?? guitarEvent(kind, message[kind.rawValue], message) ?? plainEvent(kind)
    }

    /// The messages that carry nothing but their kind.
    private static func plainEvent(_ kind: Kind) -> PageEvent? {
        switch kind {
        case .laid: .laid
        case .blank: .blank
        case .eyeOpened: .eyeOpened
        case .edgeTouched: .edgeTouched
        case .markAway: .markAway
        default: nil
        }
    }

    /// The selection and its menu, the half page ahead, where no stroke begins either, and what of the piece shows.
    private static func selectionEvent(_ kind: Kind, _ value: Any?) -> PageEvent? {
        let fields = value as? [String: Any]
        switch kind {
        case .menu:
            return .menu(fields.flatMap { place in number(place["left"]).map { CGPoint(x: $0, y: number(place["top"]) ?? 0) } })
        case .chosen:
            return span(fields).map { .chosen(fields ?? [:], start: $0.start, end: $0.end) }
        case .cleared:
            return fields.map { .cleared(gesture: $0["gesture"] as? String) }
        case .picked:
            return fields.flatMap { picked in (picked["id"] as? String).map { .picked(id: $0, picked) } }
        case .zoomSelection:
            return .zoomSelection(fields)
        case .bar:
            return span(fields).map { .bar(start: $0.start, end: $0.end) }
        case .handles:
            return (value as? [[String: Any]]).map { .handles(points($0)) }
        case .ahead:
            return .ahead(rect(fields))
        case .fall:
            return fields.map { .fall(number($0["tick"])) }
        case .sheet:
            guard let stretch = ticks(fields?["start"], fields?["end"]), let lines = ticks(fields?["from"], fields?["to"]) else { return nil }
            return .sheet(SheetInView.Shown(stretch: stretch, lines: lines))
        default:
            return nil
        }
    }

    /// A marker tapped over the bars, at its bottom left: a draft's приём number, a seam's diamond, an anchor's mark, else a
    /// version's or a place's label at its bar.
    private static func markerTap(_ value: Any?, _ message: [String: Any]) -> PageEvent? {
        let left = number(message["left"]) ?? 0
        let bottom = number(message["bottom"]) ?? 0
        let top = number(message["top"])
        if let key = message["technique"] as? String { return .techniqueNumber(key, left: left, bottom: bottom, top: top) }
        if let key = message["seam"] as? String { return .seamDiamond(key, left: left, bottom: bottom, top: top) }
        if let key = message["anchor"] as? String { return .anchorMark(key, left: left, bottom: bottom, top: top) }
        return number(value).map { .performanceBar(Int($0), left: left, bottom: bottom, top: top) }
    }

    /// A mark on the score tapped that names what it marks: a margin note, a Check flag, a phrase's number,
    /// a part's letter, or a tap of the pencil's boundary tool.
    private static func tapEvent(_ kind: Kind, _ value: Any?) -> PageEvent? {
        switch kind {
        case .noteMarker:
            return (value as? String).map { .noteMarker($0) }
        case .checkFlag:
            return number(value).map { .checkFlag(Int($0)) }
        case .unreadPage:
            return number(value).map { .unreadPage(Int($0)) }
        case .differBar:
            return number(value).map { .differBar(Int($0)) }
        case .phraseMark:
            return number(value).map { .phraseMark(Int($0)) }
        case .partMark:
            guard let fields = value as? [String: Any], let phrase = number(fields["phrase"]), let part = number(fields["part"]) else { return nil }
            return .partMark(phrase: Int(phrase), part: Int(part))
        case .sign:
            guard let fields = value as? [String: Any], let index = number(fields["index"]), let tick = number(fields["tick"]) else { return nil }
            return .sign(Int(index), tick: tick)
        case .phraseBoundary:
            let fields = value as? [String: Any]
            if let at = number(fields?["set"]) { return .phraseBoundary(at: at, remove: false) }
            return number(fields?["remove"]).map { .phraseBoundary(at: $0, remove: true) }
        default:
            return nil
        }
    }

    /// The sign of a place that is no phrase, by its span, or the plate of a try that stands in the piece, by its start.
    private static func placeEvent(_ kind: Kind, _ value: Any?) -> PageEvent? {
        guard let fields = value as? [String: Any], let onset = number(fields["onset"]) else { return nil }
        if kind == .standingTry { return (fields["back"] as? Bool).map { .standingTry(at: onset, back: $0) } }
        guard kind == .placeMark, let end = number(fields["end"]), end > onset else { return nil }
        return .placeMark(onset..<end)
    }

    /// The signs of the labels of приёмы: one tapped, where they are drawn, and a place led elsewhere.
    private static func labelEvent(_ kind: Kind, _ value: Any?) -> PageEvent? {
        switch kind {
        case .labelMark:
            guard let fields = value as? [String: Any], let onset = number(fields["onset"]), let end = number(fields["end"]), end > onset,
                  let left = number(fields["left"]), let top = number(fields["top"]), let right = number(fields["right"]),
                  let bottom = number(fields["bottom"]) else { return nil }
            return .labelMark(onset..<end, at: CGRect(x: left, y: top, width: right - left, height: bottom - top))
        case .labelSpots:
            return (value as? [[String: Any]]).map { .labelSpots($0.compactMap(labelSpot)) }
        case .labelMoved:
            return LabelMoved(value).map { .labelMoved($0) }
        default:
            return nil
        }
    }

    /// A guitar version's tablature note or chord name tapped (v1.9 и-3), or a digit of the fingering or a notehead (v1.10),
    /// with where it is.
    private static func guitarEvent(_ kind: Kind, _ value: Any?, _ message: [String: Any]) -> PageEvent? {
        let left = number(message["left"]) ?? 0
        let bottom = number(message["bottom"]) ?? 0
        switch kind {
        case .tabNote:
            return (value as? String).map { .tabNote($0, left: left, bottom: bottom, top: number(message["top"])) }
        case .chordName:
            return number(value).map { .chordName(Int($0), left: left, bottom: bottom, top: number(message["top"])) }
        case .finger:
            return (value as? String).map { .finger($0, left: left, bottom: bottom, top: number(message["top"])) }
        default:
            return nil
        }
    }

    /// The pages, the version's markers on them and the playheads.
    private static func markEvent(_ kind: Kind, _ value: Any?, _ message: [String: Any]) -> PageEvent? {
        let fields = value as? [String: Any]
        switch kind {
        case .pages:
            return fields.map { .pages(first: int($0["first"]), last: int($0["last"]), count: int($0["count"]), end: $0["end"] as? Bool == true) }
        case .performanceBar:
            return markerTap(value, message)
        case .phraseMoved:
            return fields.flatMap { moved in number(moved["from"]).flatMap { from in number(moved["to"]).map { .phraseMoved(from: from, to: $0) } } }
        case .playheadAway:
            return number(value).map { .playheadAway($0) }
        case .place:
            return span(fields).map { .place(start: $0.start, end: $0.end) }
        case .heads:
            return (value as? [[String: Any]]).map { .heads(grips($0)) }
        case .drag:
            return PlayheadGesture(message: value).map { .drag($0) }
        case .coloured:
            return span(fields).map { .coloured(start: $0.start, end: $0.end) }
        case .markMoved:
            return fields.flatMap { place in number(place["left"]).map { PageEvent.markMoved(CGPoint(x: $0, y: number(place["bottom"]) ?? 0), top: number(place["top"])) } }
        default:
            return nil
        }
    }

    private static func number(_ value: Any?) -> Double? { (value as? NSNumber)?.doubleValue }

    private static func ticks(_ from: Any?, _ to: Any?) -> Range<Double>? {
        guard let from = number(from), let to = number(to), to >= from else { return nil }
        return from..<to
    }

    private static func int(_ value: Any?) -> Int { Int(number(value) ?? 0) }

    private static func rect(_ fields: [String: Any]?) -> CGRect? {
        guard let fields, let left = number(fields["left"]), let top = number(fields["top"]),
              let right = number(fields["right"]), let bottom = number(fields["bottom"]) else { return nil }
        return CGRect(x: left, y: top, width: max(0, right - left), height: max(0, bottom - top))
    }

    private static func labelSpot(_ fields: [String: Any]) -> LabelSpot? {
        guard let onset = number(fields["onset"]), let end = number(fields["end"]), end > onset, let target = rect(fields) else { return nil }
        return LabelSpot(place: onset..<end, target: target)
    }

    private static func span(_ fields: [String: Any]?) -> (start: Double, end: Double)? {
        guard let fields, let start = number(fields["start"]), let end = number(fields["end"]) else { return nil }
        return (start, end)
    }

    private static func points(_ spots: [[String: Any]]) -> [CGPoint] {
        spots.compactMap { spot in number(spot["x"]).map { CGPoint(x: $0, y: number(spot["y"]) ?? 0) } }
    }

    /// The playheads' handles, each from its top to its bottom; a handle without them is the point at its centre.
    private static func grips(_ spots: [[String: Any]]) -> [HeadGrip] {
        spots.compactMap { spot in
            guard let x = number(spot["x"]) else { return nil }
            let y = number(spot["y"]) ?? 0
            return HeadGrip(top: CGPoint(x: x, y: number(spot["top"]) ?? y), bottom: CGPoint(x: x, y: number(spot["bottom"]) ?? y))
        }
    }
}
