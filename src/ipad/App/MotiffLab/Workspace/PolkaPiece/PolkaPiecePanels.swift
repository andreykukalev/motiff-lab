import SwiftUI

/// The piece screen's open panel as its view, beside or over the notes (PolkaPieceScreen.Panel): the
/// phrases', «Инструменты» and the others, with what a panel opens in its own place. The screen owns which panel is
/// open; this chooses the view and hands the screen's actions on.
struct PolkaPiecePanels: View {
    @ObservedObject var session: PolkaPieceSession
    /// Observed for the place a panel's header names.
    @ObservedObject var selection: SelectionModel
    let open: PolkaPieceScreen.Panel
    let layout: PolkaPiecePanelLayout
    @Binding var panel: PolkaPieceScreen.Panel?
    /// The rows of «Фразы» marked to stand side by side.
    @Binding var marked: [PhrasePlace]?
    /// «Назвать» and «Переименовать»: the screen asks the name in its dialog.
    let ask: (PolkaPieceDialog) -> Void
    /// The pencil taken with a tool (PolkaPencil).
    let pencil: (PolkaPencilTool?) -> Void
    /// «Показать рядом» of two marked rows.
    let compare: ([PhrasePlace]) -> Void
    let assistant: PolkaAssistantLinks?
    let materials: PolkaPieceMaterials
    let details: PolkaPieceDetails?
    let cards: PolkaToolCards
    /// The piece's PDF is over its notes, and what opens the panel «Падающие ноты», from it or from the notes.
    let overPdf: Bool
    let fall: (PolkaFallingWindow.View) -> Void

    private var text: UIText { session.text }

    /// The chosen place as a panel's header names it.
    private var place: PolkaPanelPlace? { selection.selection.map { session.toolPlace($0) } }

    var body: some View {
        shown.polkaPanelLeft(open, at: open.isAboutPlace ? selection.selection.map { $0.onset..<$0.end } : nil)
    }

    @ViewBuilder private var shown: some View {
        switch open {
        case .place:
            // The shelf's popover (PolkaPieceShelfMiddle).
            EmptyView()
        case .tools:
            PolkaToolsPanel(session: session, cards: cards, layout: layout, leads: PolkaToolsLeads(
                overPdf: overPdf, toNotes: toNotes, fall: fall,
                facts: { panel = .rhythmFacts }, harmony: { panel = .harmony }, chord: correctChord, name: ask, close: { panel = nil }))
        case .metronome:
            PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.metronome"], icon: .metro, row: PolkaMetronomeWith(text: text),
                                text: text, close: { panel = nil }) {
                PolkaMetronomePanel(text: text)
            } footer: {
                EmptyView()
            }
        case .bookmarks, .contents:
            PolkaContentsPanel(session: session, whole: open == .contents, layout: layout, ask: ask, close: { panel = nil })
        case .phrases:
            PolkaPhrasesPanelHost(session: session, selection: selection, layout: layout, marked: $marked,
                                  name: { ask(.name($0)) }, pencil: { pencil(.boundary) }, show: compare,
                                  close: { panel = nil })
        case .rhythmFacts:
            PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.rhythm.facts.title"], icon: .rhythm, place: place, text: text,
                                close: { panel = nil }) {
                PolkaRhythmFacts(findings: session.tools.rhythm.findings, alone: session.tools.rhythm.findings.alone, selection: selection,
                                 soundWaits: session.soundWaits, pickupBeat: session.player.barBeats.pickupBeat, text: text)
            }
        case .harmony:
            PolkaHarmonyPanel(session: session, layout: layout, selection: selection, harmony: session.offers.harmony, standing: session.tools.drafts.standing,
                              place: place, correct: correctChord, close: { panel = nil })
        case .ownChord:
            PolkaOwnChordPanel(session: session, layout: layout, own: session.offers.harmony.chord, sound: session.tools.answersSound, close: { panel = nil })
        case .structure:
            PolkaStructurePanel(session: session, layout: layout, panel: $panel, structure: session.offers.structure, standing: session.tools.drafts.standing)
        case .sectionGuess:
            PolkaSectionGuessPanel(session: session, layout: layout, panel: $panel, structure: session.offers.structure)
        case .playNow:
            PolkaPlayNowPanel(session: session, layout: layout, byChords: {
                // The notes come back with the chords over them.
                session.tools.acts.beside?.leave(in: session)
                panel = .byChords
            }, close: { panel = nil })
        case .byChords:
            PolkaByChordsPanel(session: session, layout: layout, close: { panel = nil })
        case .drafts:
            PolkaDraftsPanel(drafts: session.tools.drafts, standing: session.tools.drafts.standing, place: selection.selection.map { session.toolPlace($0).name }, text: text, layout: layout,
                             bars: { session.player.barBeats.address(of: $0) }, take: {
                                 cards.show(.draft)
                                 panel = .tools
                             }, close: { panel = nil })
        case .assistant:
            PolkaAssistantPanel(session: session, layout: layout, open: { assistant?.open($0) }, details: details?.open, correct: correctChord, rename: { ask(.conversation($0)) },
                                close: { panel = nil })
        case .materials:
            PolkaMaterialsPanel(materials: materials, layout: layout, close: { panel = nil })
        case .note:
            PolkaNotePanel(session: session, layout: layout)
        case .sample(let title):
            PolkaPiecePanelHost(layout: layout, title: title, icon: nil, text: text,
                                close: { panel = nil }) {
                EmptyView()
            }
            .onAppear { PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame) }
        }
    }

    /// Opens the sheet of a bar's chord in the panel's place, at the notes, where the chord is to stand.
    private func correctChord(_ bar: Int) {
        toNotes()
        session.offers.harmony.chord.open(bar: bar)
        panel = .ownChord
    }

    private func toNotes() {
        if overPdf { materials.showNotes() }
    }
}
