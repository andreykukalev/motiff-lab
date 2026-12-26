import SwiftUI

/// The notes' screen's open panel, one at a time. Its × or pull, or the shelf's button that shows it, closes it, and the same
/// button opens it again (IN-02): «Инструменты» the tool that was open, their list from the tool itself. A window (IN-47) is kept
/// behind the notes, unseen, since what it shows is in the notes it covered: a suggested finger, a sign, an answer's bars. How
/// a panel itself was left is PolkaPanelsMemory's.
struct PolkaOpenPanel: Equatable {
    /// The panel open, seen or behind the notes.
    private(set) var kept: PolkaPieceScreen.Panel?
    private(set) var behind = false
    /// What «Инструменты» opens: the tool open last, or their list.
    private var tool = PolkaPieceScreen.Panel.tools
    /// A panel stands over the notes as a window, not beside them.
    var isWindow = false
    /// The piece's PDF is over its notes: only the tools that stand over it too open there.
    var overPdf = false

    init(_ panel: PolkaPieceScreen.Panel? = nil) { shown = panel }

    /// The panel seen; set, it is open and before the notes, or closed (nil).
    var shown: PolkaPieceScreen.Panel? {
        get { behind ? nil : kept }
        set {
            kept = newValue
            behind = false
            if let newValue, newValue == .tools || newValue.isTool { tool = newValue }
        }
    }

    /// Back to the notes from its window.
    mutating func leave() { behind = kept != nil }

    /// Whether `button` of the shelf shows its panel now, «Инструменты» any of the tools.
    func shows(_ button: PolkaPieceScreen.Panel) -> Bool {
        guard let shown else { return false }
        return shown == button || button == .tools && shown.isTool
    }

    /// A button of the shelf: closes the panel it shows, else opens its own.
    mutating func press(_ button: PolkaPieceScreen.Panel) {
        if !shows(button) {
            shown = button == .tools && (!overPdf || tool.standsOverPdf) ? tool : button
        } else if isWindow {
            leave()
        } else {
            shown = nil
        }
    }
}

extension PolkaPieceScreen.Panel {
    /// One of the tools, which «Инструменты» opens by itself or by another of them, and from which «‹ Инструменты» leads back to
    /// their list.
    var isTool: Bool {
        switch self {
        case .metronome, .rhythm, .rhythmFacts, .takes, .chords, .reading, .signs, .fingering: true
        case .place, .phrases, .tools, .assistant, .sample: false
        }
    }

    /// What it holds is of the chosen place, so another place begins it anew; the others are of the piece.
    var isAboutPlace: Bool {
        switch self {
        case .place, .rhythmFacts, .takes, .chords, .signs, .fingering: true
        case .phrases, .tools, .metronome, .rhythm, .reading, .assistant, .sample: false
        }
    }
}
