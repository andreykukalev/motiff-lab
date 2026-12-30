import SwiftUI

extension PolkaPieceScreen {
    /// The panel open: the place's (PolkaPlacePanel, a popover over the shelf's middle), the phrases', «Инструменты» (PolkaToolsPanel, B-06), the metronome's (PolkaMetronomePanel,
    /// B-44), «Ритм» (PolkaRhythmPanel, B-41) and its «Ритм места» (PolkaRhythmFacts, B-45), the takes'
    /// (PolkaTakesPanel, O-03), «Аккорды по кругу» (PolkaChordsPanel, B-49), or a Debug build's sample panel by its
    /// title (the tempo's is the shelf's window, PolkaPieceTempo).
    enum Panel: Hashable {
        case place
        /// «Закладки» of the top bar and «Оглавление» of «Ещё», the same list (PolkaContentsPanel).
        case bookmarks
        case contents
        /// «Фразы», from «Ещё» (PolkaPhrasesPanel).
        case phrases
        case tools
        case metronome
        case rhythm
        case rhythmFacts
        case takes
        case chords
        /// «Помощь в чтении» in its three parts (PolkaHelpSegments): «Названия» (PolkaNamesPanel, IN-28), «Знаки»
        /// (PolkaSignsPanel, IN-31) and «Пальцы» (PolkaFingeringPanel, B-92, O-01).
        case reading
        case signs
        case fingering
        /// «Ассистент» (PolkaAssistantPanel, B-24, B-04).
        case assistant
        /// «Материалы пьесы» (PolkaMaterialsPanel, B-76, B-124).
        case materials
        case sample(String)

        /// Whether it opens over the piece's PDF too (PS-12); the others are of what only the notes show or sound.
        var standsOverPdf: Bool { [.tools, .metronome, .assistant, .materials].contains(self) }
    }
}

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
            let last = tool
            shown = button == .tools && (!overPdf || tool.standsOverPdf) ? tool : button
            // The list in the place of a tool that cannot stand over the PDF: at the notes it is the tool again.
            if overPdf { tool = last }
        } else if isWindow {
            leave()
        } else {
            shown = nil
        }
    }
}

extension PolkaPieceScreen.Panel {
    /// What a tool's «‹» leads to: the list of the tools, or the tool it was opened from (behavior.ru.md, «‹ Инструменты»). nil for
    /// what opens by itself, the list and the metronome, which has its own button on the shelf.
    var stepBack: Self? {
        switch self {
        case .rhythm, .takes, .chords, .reading, .signs, .fingering: .tools
        case .rhythmFacts: .rhythm
        case .place, .bookmarks, .contents, .phrases, .tools, .metronome, .assistant, .materials, .sample: nil
        }
    }

    /// One of the tools, which «Инструменты» opens by itself or by another of them.
    var isTool: Bool { stepBack != nil }

    /// Where what a tool does goes on: in every tool and between them, in their list and at the metronome.
    var isAmongTools: Bool { isTool || self == .tools || self == .metronome }

    /// The words' key of its name on the way back to it.
    var backTitle: String {
        switch self {
        case .rhythm: "polkaPiece.rhythm"
        default: "polkaPiece.tools"
        }
    }

    /// What it holds is of the chosen place, so another place begins it anew; the others are of the piece.
    var isAboutPlace: Bool {
        switch self {
        case .place, .rhythmFacts, .takes, .chords, .signs, .fingering: true
        case .bookmarks, .contents, .phrases, .tools, .metronome, .rhythm, .reading, .assistant, .materials, .sample: false
        }
    }
}

extension View {
    /// The way back from `panel` to the one it was opened from (`stepBack`), in its header.
    func polkaStepsBack(from panel: PolkaPieceScreen.Panel?, _ text: UIText, to open: @escaping (PolkaPieceScreen.Panel) -> Void) -> some View {
        environment(\.polkaPanelBack, panel?.stepBack.map { step in
            let name = text[step.backTitle]
            return PolkaPanelBack(title: name, spoken: text.format("polkaPiece.panelBack.spoken", name)) { open(step) }
        })
    }
}
