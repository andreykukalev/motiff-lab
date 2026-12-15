import SwiftUI

// The old interface's words and colours for what Marks' kept types tell by a value (v2.0 stage 0,
// docs/v20-kept-layer.md): it goes with `UIText` and the old kit at the cutover, and no kept type reads it.

extension BookmarkCategory {
    /// The ink's colour from the design kit.
    var color: Color { HighlightInk.color(ink) }
}

extension Bookmark {
    /// "bars 9–12", or "bar 9".
    func bars(_ text: UIText) -> String {
        firstBar == lastBar
            ? text.format("bars.one", String(firstBar))
            : text.format("bars.range", String(firstBar), String(lastBar))
    }
}

extension MarksShelf {
    /// The ink's name: "carmine", "forest green".
    static func inkName(_ ink: String, _ text: UIText) -> String {
        text["ink.\(ink)"]
    }
}

extension EditsLayerState {
    /// The one line under the switch: off, the notes as recognised; on, how many corrections, how many no longer fit and
    /// how many were laid on a near note.
    func stateLine(_ text: UIText) -> String {
        guard on else { return text["edits.off"] }
        var parts = [text.count("edits.count", count)]
        if !unfit.isEmpty { parts.append(text.count("edits.unfit", unfit.count)) }
        if !moved.isEmpty { parts.append(text.format("edits.moved", String(moved.count))) }
        return parts.joined(separator: " · ")
    }
}

extension ReadingMarkChoice {
    /// The menu item's words: "5/4", "2 sharps", "Bass clef, lower staff", "Triplets here", "Hands swapped".
    func label(_ text: UIText) -> String {
        let staffName = text[staff == 2 ? "whatsWrong.staff.lower" : "whatsWrong.staff.upper"]
        switch kind {
        case "meter": return value ?? ""
        case "key":
            let number = Int(value ?? "") ?? 0
            if number == 0 { return text["whatsWrong.value.key.none"] }
            return number > 0 ? text.count("whatsWrong.value.key.sharps", number) : text.count("whatsWrong.value.key.flats", -number)
        case "clef": return text.format("whatsWrong.onStaff", text["whatsWrong.value.clef.\(value ?? "")"], staffName)
        case "octave": return text.format("whatsWrong.onStaff", text["whatsWrong.value.octave.\(value ?? "")"], staffName)
        case "triplets": return text["whatsWrong.value.triplets.\(value ?? "")"]
        default: return text["whatsWrong.kind.\(kind)"]
        }
    }
}

extension CheckShelf {
    /// The drawer's heading (E-sheets-1): the bars to review; with none open, a recording's note lengths still to check
    /// (#352), since «Every bar checked» would be false over them; with neither, every bar checked. A length mark goes when
    /// its note is fixed, or with Looks right on its bar's flags.
    func heading(_ text: UIText) -> String {
        open > 0 ? text.count("check.toReview", openBars.count) : lengths.isEmpty ? text["check.allDone"] : text["check.lengthsHeading"]
    }

    /// "Read from a scan by homr 0.7.0. Compare each flagged bar with the page: …"; without a flag, where the notes come
    /// from alone, since there is no flagged bar to compare (E-sheets-1).
    func how(_ text: UIText) -> String {
        let source: String
        switch (origin, engine) {
        case ("scanned", let engine?): source = text.format("check.fromScan", engine)
        case ("transcribed", let engine?): source = text.format("check.fromRecording", engine)
        default: source = ""
        }
        guard hasFlags else { return source }
        let flagged = text[origin == "transcribed" ? "check.howRecordingShort" : "check.howScanShort"]
        return source.isEmpty ? flagged : source + " " + flagged
    }

    /// "Bar too long, grace notes": a bar's reasons, each once.
    static func reasonNames(_ flags: [CheckFlagEntry], _ text: UIText) -> String {
        var names: [String] = []
        for flag in flags where !names.contains(flag.name) { names.append(flag.name) }
        let locale = Locale(identifier: text.language)
        return names.enumerated().map { $0.offset == 0 ? $0.element : $0.element.lowercased(with: locale) }.joined(separator: ", ")
    }
}

extension NoteCorrections.Place {
    /// "bar 3, beat 2" or "bar 3, beat 2 + a 16th".
    func text(_ text: UIText) -> String {
        offset.map { text.format("notes.atOffset", String(bar), String(beat), $0) } ?? BarBeat(bar: bar, beat: beat).words(text)
    }
}

extension PageSummaryLine {
    /// «Страница 4: 9 из 12 тактов под вопросом», for a page as `check` counts it.
    static func of(_ page: CheckPageEntry, _ text: UIText) -> PageSummaryLine {
        of(page.page, JoinedPage(bars: page.bars, doubtful: page.doubtful, quality: page.quality), text)
    }
}
