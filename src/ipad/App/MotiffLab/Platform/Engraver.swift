import CoreGraphics
import Foundation
import Verovio

/// Verovio, built from its source with one patch as Verovio.xcframework (src/ipad/Verovio), called through its own C
/// functions (tools/c_wrapper.h). It is the same engraver and version as the web app's (0008), so a piece lays out on
/// the same pages. The strings Verovio returns belong to the toolkit, so each one is copied before the next call.
final class Engraver {
    private let toolkit: UnsafeMutableRawPointer

    /// - Parameter resourcePath: the folder with Verovio's font data (verovio-data in the app).
    init(resourcePath: String = Engraver.bundledResourcePath) {
        toolkit = resourcePath.withCString { vrvToolkit_constructorResourcePath($0)! }
    }

    deinit {
        vrvToolkit_destructor(toolkit)
    }

    static var bundledResourcePath: String {
        Bundle.main.path(forResource: "verovio-data", ofType: nil) ?? ""
    }

    var version: String { String(cString: vrvToolkit_getVersion(toolkit)) }

    @discardableResult
    func setOptions(_ json: String) -> Bool {
        json.withCString { vrvToolkit_setOptions(toolkit, $0) }
    }

    /// Loads MEI and lays it out into pages.
    func load(_ mei: String) -> Bool {
        mei.withCString { vrvToolkit_loadData(toolkit, $0) }
    }

    var pageCount: Int { Int(vrvToolkit_getPageCount(toolkit)) }

    /// One page as SVG; pages count from 1.
    func svg(page: Int) -> String {
        String(cString: vrvToolkit_renderToSVG(toolkit, Int32(page), false))
    }

    /// When each engraved note and rest sounds and where each measure starts, in quarter notes: the timemap the web
    /// app's score timeline reads (Scripts/score/score-timeline.ts), as JSON.
    func timemap() -> String {
        #"{"includeRests": true, "includeMeasures": true}"#.withCString { String(cString: vrvToolkit_renderToTimemap(toolkit, $0)) }
    }

    /// An A4 page in Leland, the redesign's music font, with its paper margins: the options every engraving of a piece
    /// begins with, whose page's size its own lines change (`PieceSheet`); `A4_LAYOUT` in
    /// Scripts/score/score-page.ts, on which the page's tests lay notes out, is the same. Version 0.5.5 (#521 section 14):
    /// 20 mm margins at the top and the bottom and the systems spread down each page but the last, as a typeset page has
    /// them, and the title clear of a tempo mark over the first system; a repeat is never played twice in the timemap
    /// (`expandNever`). tests/shared/score-pdf.test.mjs keeps the two equal.
    static let a4Leland = """
    {"font": "Leland", "scale": 50, "pageWidth": 2100, "pageHeight": 2970, "pageMarginLeft": 150, "pageMarginRight": 150,
     "pageMarginTop": 200, "pageMarginBottom": 200, "spacingSystem": 14, "spacingStaff": 10, "bottomMarginHeader": 5,
     "adjustPageHeight": false, "justifyVertically": true, "breaks": "auto", "header": "auto", "footer": "none", "svgViewBox": true,
     "expandNever": true}
    """

    /// Even bars («Ровные», testing item 35): the bars take room by their length, so the playhead keeps one pace; the web app's `EVEN_SPACING` in Scripts/score/score-page.ts, which tests/shared/score-pdf.test.mjs keeps equal.
    static let evenSpacing = """
    {"spacingLinear": 0.08, "spacingNonLinear": 0.9}
    """

    /// Verovio's own spacing, by the notes: given outright for «Плотные», as a toolkit keeps the options it was last set; the web app's `NOTE_SPACING`.
    static let noteSpacing = """
    {"spacingLinear": 0.25, "spacingNonLinear": 0.6}
    """

    /// The A4 page's options, its bars as even as `evenness` says (1 by their length, 0 by their notes, or between), and
    /// those `changed` (a piece's own page, `PieceSheet`).
    static func a4(evenness: Double, changed: [String: Any] = [:]) -> String {
        func read(_ options: String) -> [String: Any] { (try? JSONSerialization.jsonObject(with: Data(options.utf8))) as? [String: Any] ?? [:] }
        let even = read(evenSpacing)
        let spacing = read(noteSpacing).reduce(into: [String: Any]()) { spacing, option in
            guard let dense = option.value as? Double, let even = even[option.key] as? Double else { return }
            spacing[option.key] = dense * (1 - evenness) + even * evenness
        }
        let options = read(a4Leland).merging(spacing) { _, new in new }.merging(changed) { _, new in new }
        guard let written = try? JSONSerialization.data(withJSONObject: options, options: .sortedKeys) else { return a4Leland }
        return String(decoding: written, as: UTF8.self)
    }

    /// The room under the first page's title for a guitar version's chord legend (v1.9 и-1): `bottomMarginHeader` at the
    /// most Verovio takes, in its units (half a staff space); tests/shared/chord-legend.test.mjs reads it.
    static let legendRoom = 24

    /// A guitar version's options (v1.9 и-1, ADR 0038): the page's `options` as they are, with room under the title for the
    /// chord legend (`legendRoom`) when the version has one. The header shows on the first page only, so the others keep
    /// their systems.
    static func guitar(_ options: String, legend: Bool) -> String {
        guard legend, var object = (try? JSONSerialization.jsonObject(with: Data(options.utf8))) as? [String: Any] else { return options }
        object["bottomMarginHeader"] = legendRoom
        guard let data = try? JSONSerialization.data(withJSONObject: object, options: .sortedKeys) else { return options }
        return String(decoding: data, as: UTF8.self)
    }

    /// The pages of a piece's notation as SVG with Verovio's timemap: music-core writes the MEI (`notation`), Verovio
    /// lays it out on the piece's own lines (`PieceLayout`). Call it through `MusicCore.run`. `spacing` is how wide the bars
    /// are where the piece has it not chosen; with `semitones`, the notes moved that far from the written ones (the key
    /// shown, v1.10). The piano's fingers are never engraved: they are the page's layer over the notes
    /// (ScoreFingering.swift). A failure is told in `language`.
    static func engrave(piece: Int32, title: String, former: FormerView = FormerView(), semitones: Int = 0, language: String = AppLanguage.current) -> Result<Engraving, EngraveError> {
        PieceLayout.engrave(piece: piece, title: title, former: former, semitones: semitones, language: language)
    }

    /// The notation of the bars of a phrase in focus on their own (0018 section 4), the excerpt music-core writes
    /// (`notation` with `bars`, 0021), which `LargeNotes` lays out for the card's room. Call it through `MusicCore.run`.
    /// With `ossia` the variation being tried is engraved above the original, bar for bar (0021); with `version` instead,
    /// another version of the piece as the performer has it (0022, section 5). With `semitones`, all moved as the pages are.
    static func cardNotation(piece: Int32, firstBar: Int, lastBar: Int, ossia: Bool = false, version: String? = nil, semitones: Int = 0) -> Result<Notation, EngraveError> {
        let above = ossia ? ", \"ossia\": \"variation\"" : version.map { ", \"ossia\": \(jsonString($0))" } ?? ""
        let moved = semitones == 0 ? "" : ", \"semitones\": \(semitones)"
        return notation(piece: piece, request: "{\"bars\": {\"first\": \(firstBar), \"last\": \(lastBar)}\(above)\(moved)}", language: AppLanguage.current)
    }

    /// A piece's whole notation, `semitones` from the written notes, headed by `title`.
    static func notation(piece: Int32, title: String, semitones: Int, language: String) -> Result<Notation, EngraveError> {
        let request = semitones == 0 ? "{\"title\": \(jsonString(title))}" : facadeRequest(KeyChoice.fields(["title": title], moved: semitones))
        return notation(piece: piece, request: request, language: language)
    }

    /// music-core's `notation` answer: the MEI, and what is told of it beside.
    private static func notation(piece: Int32, request: String, language: String) -> Result<Notation, EngraveError> {
        guard let answer = facadeObject(PieceCore(piece: piece).send(.notation, request)) else {
            return .failure(EngraveError(.noNotation, language: language))
        }
        guard let mei = answer["mei"] as? String, !mei.isEmpty else {
            return .failure(.core(answer["message"] as? String, else: .noNotation, language: language))
        }
        let ossias = (answer["ossias"] as? [[String: Any]] ?? []).map { ossia in
            Engraving.Ossia(
                staves: (ossia["staves"] as? [[String: Any]] ?? []).compactMap { ($0["number"] as? NSNumber)?.intValue },
                prefix: ossia["idPrefix"] as? String ?? "",
                added: ossia["added"] as? [String] ?? [],
                artefacts: ossia["artefacts"] as? [String] ?? []
            )
        }
        return .success(Notation(mei: mei, ossias: ossias, appWrittenBars: Engraving.appWrittenBars(in: answer), greyNotes: Engraving.greyNotes(in: answer)))
    }

    /// The notation laid out by Verovio with `options`.
    static func layOut(_ notation: Notation, options: String, language: String) -> Result<Engraving, EngraveError> {
        layOut(mei: notation.mei, options: options, language: language).map(notation.engraving)
    }

    /// MEI music-core wrote laid out by Verovio with `options`: its pages and timemap (the notation's, and a guitar
    /// version's, `guitar.view`). Call it through `MusicCore.run`. A failure is told in `language`.
    static func layOut(mei: String, options: String, language: String) -> Result<Engraving, EngraveError> {
        let engraver = Engraver()
        engraver.setOptions(options)
        guard engraver.load(mei) else {
            return .failure(EngraveError(.notLaidOut, language: language))
        }
        let pages = (1...max(engraver.pageCount, 1)).map { engraver.svg(page: $0) }
        return .success(Engraving(pages: pages, timemap: engraver.timemap()))
    }

    /// All of MEI's notes on one page as long as they are, laid out with `options`; nil when Verovio cannot.
    static func strip(of mei: String, options: String) -> String? {
        let engraver = Engraver()
        engraver.setOptions(options)
        return engraver.load(mei) ? engraver.svg(page: 1) : nil
    }

    /// The width and height of the first view box in an SVG: Verovio gives the music's size only so.
    static func viewBox(_ svg: String) -> (width: Double, height: Double)? {
        guard let start = svg.range(of: "viewBox=\"") else { return nil }
        let rest = svg[start.upperBound...]
        guard let end = rest.firstIndex(of: "\"") else { return nil }
        let numbers = rest[..<end].split(whereSeparator: { $0 == " " || $0 == "," }).compactMap { Double($0) }
        guard numbers.count == 4, numbers[2] > 0, numbers[3] > 0 else { return nil }
        return (numbers[2], numbers[3])
    }

    private static func jsonString(_ text: String) -> String {
        let data = (try? JSONSerialization.data(withJSONObject: [text])) ?? Data("[\"\"]".utf8)
        return String(decoding: data, as: UTF8.self).dropFirst().dropLast().description
    }
}

extension Engraver {
    /// What music-core wrote of a piece for Verovio (`notation`), and what goes with its pages (`Engraving`).
    struct Notation: Sendable {
        let mei: String
        let ossias: [Engraving.Ossia]
        let appWrittenBars: Int?
        let greyNotes: [String]

        /// The number of its first bar: 0 for a pickup, else 1; the bars after it are numbered one by one.
        var firstBar: Int {
            mei.range(of: "<measure n=\"").flatMap { Int(mei[$0.upperBound...].prefix { $0 != "\"" }) } ?? 1
        }

        /// Its MEI with no line or page begun anywhere.
        var unbroken: String {
            ["<sb />", "<pb />"].reduce(mei) { $0.replacingOccurrences(of: $1, with: "") }
        }

        /// Its MEI on the lines that begin with the bars `starts` (from 0), and on no others.
        func parted(at starts: [Int]) -> String {
            var parts = unbroken.components(separatedBy: Self.bar)
            // Part n ends where bar n begins. The line begins before a new key or meter and an ending's sign, as music-core has it.
            for start in starts where start > 0 && start < parts.count - 1 {
                let part = parts[start]
                let past = ["</measure>", "</ending>"].compactMap { part.range(of: $0, options: .backwards)?.upperBound }.max()
                parts[start].insert(contentsOf: "<sb />", at: past ?? part.endIndex)
            }
            return parts.joined(separator: Self.bar)
        }

        private static let bar = "<measure "

        /// The pages and the timemap Verovio made of it, with what music-core told of it.
        func engraving(_ plain: Engraving) -> Engraving {
            Engraving(pages: plain.pages, timemap: plain.timemap, ossias: ossias, appWrittenBars: appWrittenBars, greyNotes: greyNotes)
        }
    }
}

/// A piece laid out: its pages as SVG, Verovio's timemap as JSON, and the ossias above an excerpt.
struct Engraving: Sendable {
    /// An ossia above the original on an excerpt: its staves' numbers in the document and its notes' id prefix.
    struct Ossia: Sendable, Equatable {
        let staves: [Int]
        let prefix: String
        /// Another version's ossia: the engraved ids of the notes it adds (plum) and of its likely artefacts (grey).
        var added: [String] = []
        var artefacts: [String] = []
    }

    let pages: [String]
    let timemap: String
    var ossias: [Ossia] = []
    /// «Как напечатано» (v1.4): how many bars the app wrote itself where the notes' source record did not fit; nil for
    /// notes with no record (heard, MIDI, written as heard).
    var appWrittenBars: Int?
    /// A recording's notes written on a frame from the piece's Notes: the ids of the notes heard written grey, the likely
    /// overtones (0037 section 7; the notation answer's "artefacts", facade contract 17, v1.8 з-5); none otherwise.
    var greyNotes: [String] = []

    /// The notation answer's "appWrittenBarCount" (facade contract 14): a count, or nil for its null.
    static func appWrittenBars(in answer: [String: Any]) -> Int? {
        (answer["appWrittenBarCount"] as? NSNumber)?.intValue
    }

    /// The notation answer's "artefacts" (facade contract 17, v1.8 з-5): the grey notes' ids, none when left out.
    static func greyNotes(in answer: [String: Any]) -> [String] {
        answer["artefacts"] as? [String] ?? []
    }
}

/// Why a piece did not open or could not be laid out: music-core's own words, or a reason the app knows, with the
/// language the piece was opened in, in which it is said (`message`).
struct EngraveError: Error, Equatable, Sendable {
    enum Reason: Equatable, Sendable {
        /// Words already said: music-core's refusal, or a caller's.
        case said(String)
        /// A PDF this iPad cannot show (E-library-2).
        case unreadablePdf
        /// music-core gave no answer to read.
        case noAnswer
        /// music-core did not open the file and said nothing.
        case notOpened
        /// music-core wrote no notation.
        case noNotation
        /// Verovio could not lay the notation out.
        case notLaidOut
    }

    let reason: Reason
    /// The interface's language when it failed.
    let language: String

    init(_ reason: Reason, language: String = AppLanguage.current) {
        self.reason = reason
        self.language = language
    }

    /// Words already said, as they are.
    init(message: String) {
        self.init(.said(message))
    }

    /// What the player is told, in the language the piece was opened in.
    var message: String {
        let text = UIText.of(language)
        switch reason {
        case .said(let words): return words
        case .unreadablePdf: return text["pdf.unreadable"]
        case .noAnswer: return text["opening.noAnswer"]
        case .notOpened: return text["opening.failed"]
        case .noNotation: return text["opening.noNotation"]
        case .notLaidOut: return text["opening.notLaidOut"]
        }
    }

    /// music-core's words when it gave some, else the reason.
    static func core(_ words: String?, else reason: Reason, language: String) -> EngraveError {
        EngraveError(words.map(Reason.said) ?? reason, language: language)
    }
}
