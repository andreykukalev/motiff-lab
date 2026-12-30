import SwiftUI

/// The piece screen's open panel as its view, beside or over the notes (PolkaPieceScreen.Panel): the
/// phrases', «Инструменты» and each tool's, with what a panel opens in its own place. The screen owns which panel is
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
    let details: PolkaPieceDetails?

    private var text: UIText { session.text }

    /// The chosen place as a panel's header names it.
    private var place: PolkaPanelPlace? { selection.selection.map { session.panelPlace($0) } }

    var body: some View {
        shown.polkaPanelLeft(open, at: open.isAboutPlace ? selection.selection.map { $0.onset..<$0.end } : nil)
    }

    @ViewBuilder private var shown: some View {
        switch open {
        case .place:
            // The shelf's popover (PolkaPieceShelfMiddle).
            EmptyView()
        case .tools:
            PolkaToolsPanel(session: session, layout: layout, close: { panel = nil }) { next in
                if next == .takes || next == .reading { PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame) }
                panel = next
            }
        case .metronome:
            PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.metronome"], icon: .metro, row: PolkaMetronomeTempoRow(text: text),
                                text: text, close: { panel = nil }) {
                PolkaMetronomePanel(tempo: session.player.tempo, text: text)
            } footer: {
                EmptyView()
            }
        case .bookmarks, .contents:
            PolkaContentsPanel(session: session, whole: open == .contents, layout: layout, ask: ask, close: { panel = nil })
        case .phrases:
            PolkaPhrasesPanelHost(session: session, selection: selection, layout: layout, marked: $marked,
                                  name: { ask(.name($0)) }, pencil: { pencil(.boundary) }, show: compare,
                                  close: { panel = nil })
        case .rhythm:
            PolkaRhythmPanel(session: session, layout: layout, close: { panel = nil }) {
                panel = .rhythmFacts
            }
        case .rhythmFacts:
            PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.rhythm.facts.title"], icon: .rhythm, place: place, text: text,
                                close: { panel = nil }) {
                PolkaRhythmFacts(findings: session.tools.findings, alone: session.tools.findings.alone, selection: selection,
                                 soundWaits: session.soundWaits, pickupBeat: session.player.barBeats.pickupBeat, text: text)
            }
        case .takes:
            PolkaTakesPanel(session: session, layout: layout, close: { panel = nil })
        case .chords:
            PolkaChordsPanel(session: session, layout: layout, close: { panel = nil })
        case .reading:
            PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.reading"], icon: .read, place: place, text: text,
                                close: { panel = nil }) {
                PolkaReadingPanel(session: session, selection: selection, reading: session.score.reading.model, close: { panel = nil }) { next in
                    PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
                    panel = next
                }
            }
        case .signs:
            PolkaSignsPanel(session: session, layout: layout, close: { panel = nil })
        case .fingering:
            // «Поставить границу», where the place is no own phrase: the pencil with its boundary tool.
            PolkaFingeringPanel(session: session, layout: layout, close: { panel = nil },
                                markPhrase: { pencil(.boundary) })
        case .assistant:
            PolkaAssistantPanel(session: session, layout: layout, open: { assistant?.open($0) }, details: details?.open, rename: { ask(.conversation($0)) },
                                close: { panel = nil })
        case .sample(let title):
            PolkaPiecePanelHost(layout: layout, title: title, icon: nil, text: text,
                                close: { panel = nil }) {
                EmptyView()
            }
            .onAppear { PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame) }
        }
    }
}
