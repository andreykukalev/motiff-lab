import SwiftUI

/// «Ритм» (canvas B-41, B-43; brief 4.4.12–4.4.14), opened from «Инструменты»: what can be done with the chosen place's
/// rhythm, under the canvas's four headings. «Ритм без высоты» sounds the place as its rhythm alone, each hand on one
/// sound (PolkaRhythmModel; the shelf's repeat, speed and hand work on as usual); «Ритм двух рук одной полосой» opens
/// «Крупно» with the two hands' lanes (B-42); «Счёт над нотами» writes the count over the place (B-43); «Как устроен ритм
/// этого места» opens what the app reads of it (B-45, PolkaRhythmFacts), and stands only where the app has something to
/// say. All are the place's, so without one each says to choose it first. A row's footnote is folded into its (i), and is
/// VoiceOver's hint (kit, 21.12).
struct PolkaRhythmPanel: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var rhythm: PolkaRhythmModel
    @ObservedObject var findings: PolkaRhythmFindings
    @ObservedObject var selection: SelectionModel
    let layout: PolkaPiecePanelLayout
    let close: () -> Void
    let resize: (PolkaPanelHeight) -> Void
    /// Opens «Ритм места» in this panel's place.
    let facts: () -> Void

    init(session: PolkaPieceSession, layout: PolkaPiecePanelLayout, close: @escaping () -> Void,
         resize: @escaping (PolkaPanelHeight) -> Void, facts: @escaping () -> Void) {
        self.session = session
        rhythm = session.tools.rhythm
        findings = session.tools.findings
        selection = session.score.selectionModel
        self.layout = layout
        self.close = close
        self.resize = resize
        self.facts = facts
    }

    private var text: UIText { session.text }

    /// Why a row cannot act: no place is chosen.
    private var waits: String? {
        selection.selection == nil ? text["polkaPiece.choosePlaceFirst"] : nil
    }

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.rhythm"], icon: .rhythm,
                            place: selection.selection.map { session.panelPlace($0) }, text: text,
                            close: close, resize: resize) {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                PolkaPanelHeading(title: text["polkaPiece.rhythm.hear"])
                PolkaCard {
                    switchRow(.rhythm, text["polkaPiece.rhythm.alone"], note: text["polkaPiece.rhythm.alone.note"], on: rhythm.alone,
                              unavailable: waits ?? session.soundWaits) { rhythm.soundAlone($0) }
                }
                PolkaPanelHeading(title: text["polkaPiece.rhythm.see"])
                PolkaCard {
                    PolkaMoreItem(title: text["polkaPiece.rhythm.hands"], sign: .icon(.keys), close: close) { rhythm.enterLanes(.hands) }
                        .polkaUnavailable(waits, hint: text["polkaPiece.rhythm.hands.hint"])
                        .help(text["polkaPiece.rhythm.hands.hint"])
                }
                PolkaPanelHeading(title: text["polkaPiece.rhythm.count"])
                PolkaCard {
                    switchRow(.abc, text["polkaPiece.rhythm.counting"], note: text["polkaPiece.rhythm.counting.note"],
                              on: rhythm.counting, unavailable: waits) { rhythm.count($0) }
                }
                // Only where the app has something to say of the place's rhythm (brief 7.1 rule 19).
                if findings.facts?.isEmpty == false {
                    PolkaPanelHeading(title: text["polkaPiece.rhythm.study"])
                    PolkaCard {
                        PolkaMoreItem(title: text["polkaPiece.rhythm.facts"], sign: .icon(.search), close: {}, action: facts)
                            .accessibilityHint(text["polkaPiece.rhythm.facts.hint"])
                            .help(text["polkaPiece.rhythm.facts.hint"])
                    }
                }
            }
            .task(id: selection.selection.map { $0.onset..<$0.end }) { await findings.read() }
            .accessibilityIdentifier("ml-rhythm-panel")
        }
    }

    /// A switch's row: its name, its footnote under the (i), and the switch, off and saying why while it cannot act.
    private func switchRow(_ icon: PolkaIconName, _ title: String, note: String, on: Bool, unavailable: String?,
                           set: @escaping (Bool) -> Void) -> some View {
        PolkaPlacePanelRow(icon: icon, title: title, note: note, enabled: unavailable == nil) {
            PolkaSwitch(isOn: Binding(get: { on }, set: set), name: title, hint: [unavailable, note].compactMap { $0 }.joined(separator: ". "))
                .fixedSize()
                .polkaSwitchFrame()
                .disabled(unavailable != nil)
        }
    }
}

/// A section's name before a rule in a panel (B-41: «Услышать», «Увидеть», «Считать», «Разобрать»).
struct PolkaPanelHeading: View {
    let title: String

    var body: some View {
        HStack(spacing: PolkaSpace.sm) {
            Text(title).polkaText(PolkaType.overline).foregroundStyle(PolkaColor.textMuted).fixedSize()
                .accessibilityAddTraits(.isHeader)
            PolkaRule()
        }
    }
}
