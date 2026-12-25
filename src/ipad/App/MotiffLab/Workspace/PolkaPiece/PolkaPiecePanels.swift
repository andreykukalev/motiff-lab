import SwiftUI

/// The piece screen's open panel as its view, beside or under the notes (PolkaPieceScreen.Panel): the place's, the
/// phrases', «Инструменты» and each tool's, with what a panel opens in its own place. The screen owns which panel is
/// open and how high it stands; this chooses the view and hands the screen's actions on.
struct PolkaPiecePanels: View {
    @ObservedObject var session: PolkaPieceSession
    /// Observed for the place a panel's header names.
    @ObservedObject var selection: SelectionModel
    let open: PolkaPieceScreen.Panel
    let layout: PolkaPiecePanelLayout
    @Binding var panel: PolkaPieceScreen.Panel?
    @Binding var panelHeight: PolkaPanelHeight
    /// The rows of «Фразы» marked to stand side by side.
    @Binding var marked: [PhrasePlace]?
    /// «Назвать»: the screen asks the name of an own phrase or part.
    let name: (PhrasePlace) -> Void
    /// «Метка приёма» in the place's panel: the screen opens it over the shelf.
    let label: () -> Void
    /// The pencil taken with a tool (PolkaPencil).
    let pencil: (PolkaPencilTool?) -> Void
    /// «Показать рядом» of two marked rows.
    let compare: ([PhrasePlace]) -> Void
    let assistant: PolkaAssistantLinks?
    let details: PolkaPieceDetails?
    /// «Переименовать» of a conversation with the assistant: the screen asks its name.
    let rename: (AssistantChat) -> Void

    private var text: UIText { session.text }

    /// The chosen place as a panel's header names it.
    private var place: PolkaPanelPlace? { selection.selection.map { session.panelPlace($0) } }

    var body: some View {
        switch open {
        case .place:
            PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.place.panel"], icon: nil, text: text,
                                close: { panel = nil }, resize: { panelHeight = $0 }) {
                PolkaPlacePanel(session: session, popover: false, name: name, label: label)
            }
        case .tools:
            PolkaToolsPanel(session: session, layout: layout, close: { panel = nil }, resize: { panelHeight = $0 }) { next in
                if next == .takes || next == .reading { PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame) }
                panel = next
            }
        case .metronome:
            PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.metronome"], icon: .metro, row: PolkaMetronomeTempoRow(text: text),
                                text: text, close: { panel = nil }, resize: { panelHeight = $0 }) {
                PolkaMetronomePanel(tempo: session.player.tempo, text: text)
            } footer: {
                EmptyView()
            }
        case .phrases:
            PolkaPhrasesPanelHost(session: session, selection: selection, layout: layout, marked: $marked,
                                  name: name, pencil: { pencil(.boundary) }, show: compare,
                                  close: { panel = nil }, resize: { panelHeight = $0 })
        case .rhythm:
            PolkaRhythmPanel(session: session, layout: layout, close: { panel = nil }, resize: { panelHeight = $0 }) {
                panel = .rhythmFacts
            }
        case .rhythmFacts:
            PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.rhythm.facts.title"], icon: .rhythm, place: place, text: text,
                                close: { panel = nil }, resize: { panelHeight = $0 }) {
                PolkaRhythmFacts(findings: session.tools.findings, alone: session.tools.findings.alone, selection: selection,
                                 soundWaits: session.soundWaits, pickupBeat: session.player.barBeats.pickupBeat, text: text)
            }
        case .takes:
            PolkaTakesPanel(session: session, layout: layout, close: { panel = nil }, resize: { panelHeight = $0 })
        case .chords:
            PolkaChordsPanel(session: session, layout: layout, close: { panel = nil }, resize: { panelHeight = $0 })
        case .reading:
            PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.reading"], icon: .read, place: place, text: text,
                                close: { panel = nil }, resize: { panelHeight = $0 }) {
                PolkaReadingPanel(session: session, selection: selection, reading: session.score.reading.model, close: { panel = nil }) { next in
                    PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
                    panel = next
                }
            }
        case .signs:
            PolkaSignsPanel(session: session, layout: layout, close: { panel = nil }, resize: { panelHeight = $0 })
        case .fingering:
            // «Поставить границу», where the place is no own phrase: the pencil with its boundary tool.
            PolkaFingeringPanel(session: session, layout: layout, close: { panel = nil }, resize: { panelHeight = $0 },
                                markPhrase: { pencil(.boundary) })
        case .assistant:
            PolkaAssistantPanel(session: session, layout: layout, account: { assistant?.account($0) }, details: details?.open, rename: rename,
                                close: { panel = nil }, resize: { panelHeight = $0 })
        case .sample(let title):
            PolkaPiecePanelHost(layout: layout, title: title, icon: nil, text: text,
                                close: { panel = nil }, resize: { panelHeight = $0 }) {
                EmptyView()
            }
            .onAppear { PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame) }
        }
    }
}
