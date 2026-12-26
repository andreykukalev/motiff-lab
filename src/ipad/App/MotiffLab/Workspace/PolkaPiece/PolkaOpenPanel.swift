import SwiftUI

/// The notes' screen's open panel, one at a time, and whether the musician went back from its window to the notes
/// (kit rules, «Боковая панель и страница», 25.12; canvas NE-24): then it is kept behind them as it was, unseen, and what
/// opened it brings it back at the same place, the conversation or a finger being pinned with it.
struct PolkaOpenPanel: Equatable {
    /// The panel open, seen or behind the notes.
    private(set) var kept: PolkaPieceScreen.Panel?
    private(set) var behind = false

    init(_ panel: PolkaPieceScreen.Panel? = nil) { kept = panel }

    /// The panel seen; set, it is open and before the notes, or closed (nil).
    var shown: PolkaPieceScreen.Panel? {
        get { behind ? nil : kept }
        set {
            kept = newValue
            behind = false
        }
    }

    /// Back to the notes from its window.
    mutating func leave() { behind = kept != nil }

    /// «Инструменты» or «Спросить» on the shelf: opens its panel, or closes it. One behind the notes comes back first, one of the
    /// tools by «Инструменты», where it was opened.
    mutating func press(_ wanted: PolkaPieceScreen.Panel) {
        if behind, let kept, kept == wanted || wanted == .tools && kept.isTool {
            behind = false
        } else {
            shown = shown == wanted ? nil : wanted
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
}
