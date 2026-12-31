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
    /// The piece's PDF is over its notes, and what opens the window «Падающие ноты», from it or from the notes.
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
                overPdf: overPdf, toNotes: { if overPdf { materials.showNotes() } }, fall: fall,
                facts: { panel = .rhythmFacts }, draft: { panel = .takeDraft }, naming: { panel = .naming }, close: { panel = nil }))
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
        case .takeDraft:
            PolkaDraftTakePanel(drafts: session.tools.drafts, piece: session.piece.id, selection: selection, place: place, text: text, layout: layout) {
                // «Инструменты» open at their cards next time, not here again.
                panel = .tools
                panel = nil
            }
        case .drafts:
            PolkaDraftsPanel(drafts: session.tools.drafts, standing: session.tools.drafts.standing, selection: selection, text: text, layout: layout,
                             bars: { session.player.barBeats.address(of: $0) }, take: { panel = .takeDraft }, close: { panel = nil })
        case .naming:
            PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.nameOrNote"], icon: .pencil, place: place, text: text,
                                close: { panel = nil }) {
                PolkaNamingPanel(session: session, name: ask) {
                    guard session.piece.triesChange() else { return }
                    // The way in again is the tools' cards.
                    panel = .tools
                    session.score.startNote(over: $0)
                }
            }
        case .assistant:
            PolkaAssistantPanel(session: session, layout: layout, open: { assistant?.open($0) }, details: details?.open, rename: { ask(.conversation($0)) },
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
}
