import SwiftUI

extension PolkaPieceScreen {
    /// The panel open: the place's (PolkaPlacePanel, a popover over the shelf's middle), the phrases', «Инструменты» (PolkaToolsPanel, TL-01), whose cards
    /// hold the tools, «Ритм места» of one of them (PolkaRhythmFacts, B-45), the metronome's (PolkaMetronomePanel, B-44), or a Debug build's sample
    /// panel by its title (the tempo's is the shelf's window, PolkaPieceTempo).
    enum Panel: Hashable {
        case place
        /// «Закладки» of the top bar and «Оглавление» of «Ещё», the same list (PolkaContentsPanel).
        case bookmarks
        case contents
        /// «Фразы», from «Ещё» (PolkaPhrasesPanel).
        case phrases
        case tools
        case metronome
        case rhythmFacts
        /// «Гармония и строение» (PolkaHarmonyPanel, B-03, O-05), and the sheet of one of its chords (PolkaOwnChordPanel, B-18).
        case harmony
        case ownChord
        /// «Как устроена» of the whole piece, and what opens from it: «Сыграть сразу» (PolkaPlayNowPanel, VP-14).
        case structure
        case playNow
        /// «Вариант приложения» of the sections (PolkaSectionGuessPanel, VP-10…VP-12).
        case sectionGuess
        /// «Играть по аккордам» at the notes (PolkaByChordsPanel, B-112).
        case byChords
        /// «Черновики пьесы» of «Ещё» (PolkaDraftsPanel, B-34).
        case drafts
        /// «Ассистент» (PolkaAssistantPanel, B-24, B-04).
        case assistant
        /// «Материалы пьесы» (PolkaMaterialsPanel, B-76, B-124).
        case materials
        /// A note in words, open in the marks (PolkaNotePanel, B-67).
        case note
        case sample(String)

        /// Whether it opens over the piece's PDF too (PS-12); the others are of what only the notes show or sound.
        var standsOverPdf: Bool { [.tools, .metronome, .assistant, .materials].contains(self) }
    }
}

/// The notes' screen's open panel, one at a time. Its × or pull, or the shelf's button that shows it, closes it, and the same
/// button opens it again (IN-02): «Инструменты» their cards or what one of them opened in their place. A window (IN-47) is kept
/// behind the notes, unseen, since what it shows is in the notes it covered: a suggested finger, a sign, an answer's bars. How
/// a panel itself was left is PolkaPanelsMemory's.
struct PolkaOpenPanel: Equatable {
    /// The panel open, seen or behind the notes.
    private(set) var kept: PolkaPieceScreen.Panel?
    private(set) var behind = false
    /// Counts the times a button brought a window back from behind the notes.
    private(set) var reopened = 0
    /// What «Инструменты» opens: the cards, or what was opened from one of them and left last.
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
            let next = button == .tools && (!overPdf || tool.standsOverPdf) ? tool : button
            if behind, kept == next { reopened += 1 }
            shown = next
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
    /// What «‹» leads to: the cards of the tools, from what one of them opened in their place (behavior.ru.md, «‹ Инструменты»), or «Как устроена». nil for
    /// what opens by itself, the cards and the metronome, which has its own button on the shelf.
    var stepBack: Self? {
        switch self {
        case .rhythmFacts, .harmony: .tools
        case .ownChord: .harmony
        case .playNow: .structure
        case .place, .bookmarks, .contents, .phrases, .tools, .metronome, .drafts, .assistant, .materials, .structure, .sectionGuess, .byChords, .note, .sample: nil
        }
    }

    /// Opened from a card of «Инструменты», or from what one opened, whose button on the shelf it lights.
    var isTool: Bool { stepBack == .tools || self == .ownChord }

    /// Of the whole piece alone: it goes with it.
    var isOfWhole: Bool { [.structure, .playNow, .sectionGuess].contains(self) }

    /// What of «Сыграть сразу» it holds.
    var playNow: PolkaPlayNow.Screen? { self == .playNow ? .cards : self == .byChords ? .chords : nil }

    /// Its place's chords stand over the notes while it is open.
    var isHarmony: Bool { [.harmony, .ownChord].contains(self) }

    /// The words of its title, as the way back to it is called.
    fileprivate var title: String {
        switch self {
        case .structure: "polkaPiece.structure"
        case .harmony: "polkaPiece.harmony"
        default: "polkaPiece.tools"
        }
    }

    /// Where what a tool does goes on: at the cards, at what one of them opened and at the metronome.
    var isAmongTools: Bool { isTool || self == .tools || self == .metronome }

    /// What it holds is of the chosen place, so another place begins it anew; the others are of the piece.
    var isAboutPlace: Bool {
        switch self {
        case .place, .rhythmFacts, .harmony: true
        case .bookmarks, .contents, .phrases, .tools, .metronome, .ownChord, .drafts, .assistant, .materials, .structure, .playNow, .sectionGuess, .byChords, .note, .sample: false
        }
    }
}

extension View {
    /// The way back from `panel` to the one it was opened from (`stepBack`), in its header.
    func polkaStepsBack(from panel: PolkaPieceScreen.Panel?, _ text: UIText, to open: @escaping (PolkaPieceScreen.Panel) -> Void) -> some View {
        environment(\.polkaPanelBack, panel?.stepBack.map { step in
            let name = text[step.title]
            return PolkaPanelBack(title: name, spoken: text.format("polkaPiece.panelBack.spoken", name)) { open(step) }
        })
    }
}
