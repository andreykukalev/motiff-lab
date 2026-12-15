import SwiftUI

// The old interface's words for what Playback's kept types tell by a value (v2.0 stage 0, docs/v20-kept-layer.md): it goes
// with `UIText` at the cutover, and no kept type reads it.

extension Player {
    /// That the sound could not be loaded (`playback.failed`, in the interface's language); nil while it could.
    var problem: String? { soundFailed ? UIText.current["playback.failed"] : nil }
}

extension TempoReading {
    /// The pill: the piece tempo, and the pace beside it when it is not 100 % ("♩ = 92 · 80%").
    func pillText(at percent: Int, _ text: UIText) -> String {
        percent == 100 ? pieceText : text.format("tempoControl.reading", pieceText, String(percent))
    }

    /// What the piece tempo is, under its number: the music's own tempo, a default taken because nothing states one (an
    /// assumption, said so), worked out from a recording, or not known before a recording's bars.
    func pieceCaption(_ text: UIText) -> String {
        switch source {
        case "default": return text.format("tempoControl.pieceDefault", note, String(startBeats))
        case "inferred": return text["tempoControl.pieceInferred"]
        case "assumed": return text["tempoControl.pieceUnknown"]
        default: return text["tempoControl.pieceCaption"]
        }
    }

    /// The words of the beat counted: "quarter notes a minute" or "dotted quarters a minute".
    func beatsCaption(_ text: UIText) -> String {
        text[dotted ? "tempoControl.dottedQuarters" : "tempoControl.quarters"]
    }
}

extension TempoSetting {
    /// "Tempo ♩ = 92, playback pace 80%": the pill's tempo for VoiceOver, and its item in «⋯»; "Tempo: playback pace 100%"
    /// with no piece tempo (it read "Tempo , playback pace" before v1.13).
    func spoken(_ text: UIText) -> String {
        guard let reading else { return text.format("pill.tempoPaceLabel", String(percent)) }
        return text.format("pill.tempoLabel", reading.pieceText, String(percent))
    }
}

extension TempoRamp {
    /// «с 70 % до 100 %, +5 % каждые 2 круга»: the numbers in words, under «Постепенно ускорять».
    func words(_ text: UIText) -> String {
        text.format("ramp.summary", String(from), String(target), String(step), text.count("ramp.every", every))
    }
}

extension TempoRamp.Step {
    /// VoiceOver told the pace the ramp stepped to, in the interface's language now (E-ramp-5).
    @MainActor
    func announce() {
        let text = UIText.current
        AccessibilityNotification.Announcement(text.format(reached ? "ramp.reachedSpoken" : "ramp.stepSpoken", String(pace))).post()
    }
}

extension BarBeats {
    /// The bars a span lies in, in words (v1.11 plan item 3): «такты 7–10», «такт 7», «затакт» (`barsText`).
    func bars(_ selection: Range<Double>, _ text: UIText) -> String? {
        ends(selection).map { barsText($0.first.bar, $0.last.bar, text) }
    }

    /// What the shelf's place can read at its widest in this piece, its longest bar and beat numbers in words and the
    /// pickup's (with `short`, the bar alone, `BarBeat.barWords`): held hidden under the place, so the shelf never changes
    /// size as the place moves. Each number as many eights as it has digits (the place's digits are monospaced).
    func widest(_ text: UIText, short: Bool = false) -> [String] {
        let eights = { (number: Int) in Int(String(repeating: "8", count: String(number).count)) ?? number }
        let beat = eights(marks.map(\.place.beat).max() ?? 8)
        return [BarBeat(bar: eights(marks.last?.place.bar ?? 88), beat: beat), BarBeat(bar: 0, beat: beat)].map { short ? $0.barWords(text) : $0.words(text) }
    }
}

extension FocusModel {
    /// Expand with the old interface's words, in the interface's language as the model is made.
    convenience init(selection: SelectionModel) {
        self.init(selection: selection, words: UIText.current)
    }

    /// "bars 9–16 · phrase 3 of 16", or the bars alone for a passage that is not a unit; empty without a selection.
    func position(in text: UIText) -> String {
        place.map { $0.words(text) } ?? ""
    }
}

extension FocusScore {
    /// The card's failure in the problem line, in the words the piece was opened in.
    func cardNotEngraved(_ error: EngraveError) {
        showProblem(error.message)
    }
}

extension FocusPlace {
    func words(_ text: UIText) -> String {
        let bars = firstBar == lastBar
            ? text.format("bars.one", String(firstBar))
            : text.format("bars.range", String(firstBar), String(lastBar))
        guard let phrase else { return bars }
        return text.format("focus.position", bars, phrase.name, String(phrase.number), String(phrase.count))
    }
}

extension UIText: FocusCardWords {
    func cardLabel(_ place: FocusPlace?) -> String {
        format("focus.cardLabel", place.map { $0.words(self) } ?? "")
    }

    func back(to entry: ExpandEntry) -> String {
        self[entry.backKey]
    }

    func ossiaLabel(variation name: String) -> String {
        format("focus.ossia", name)
    }

    func ossiaLabel(version name: String) -> String {
        format("focus.version", name)
    }
}

extension ExpandEntry {
    /// The way back's word (#521 17): Back to page from the score, Collapse from the roll.
    var backKey: String {
        switch self {
        case .notes: "focus.back"
        case .roll: "focus.collapse"
        }
    }

    /// What the way back does, for a hint and VoiceOver.
    var backHintKey: String {
        switch self {
        case .notes: "focus.backHint"
        case .roll: "focus.collapseHint"
        }
    }

    /// The way back's icon: the page's back arrow, or the two arrows of Expand turned inwards (the kit's `collapse`).
    var backIcon: String {
        switch self {
        case .notes: "back"
        case .roll: "collapse"
        }
    }
}
