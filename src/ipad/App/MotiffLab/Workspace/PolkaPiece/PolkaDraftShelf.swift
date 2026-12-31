import SwiftUI

/// The shelf of a draft's sheet (canvas DR-21, DR-22; brief 4.10.6), by the notes' layout (PolkaShelfRows) and of its controls: the sound,
/// «Повтор», the hands and the metronome; in the middle the row that sounds between the arrows to the rows over and under
/// it, whose frame opens the list of the rows; then the tempo and «Изменить пробу». It observes the sound's few states, not its position.
struct PolkaDraftShelf: View {
    @ObservedObject var draft: PolkaDraft
    @ObservedObject private var sound: PolkaDraftSound
    let text: UIText
    @Binding var panel: PolkaDraftScreen.Panel?
    /// Back to the rows, while the notes of the row chosen are changed by hand (B-31): the row stays then, without the arrows and the list.
    let endByHand: (() -> Void)?
    @State private var tempoOpen = false
    @State private var listOpen = false

    init(draft: PolkaDraft, text: UIText, panel: Binding<PolkaDraftScreen.Panel?>, endByHand: (() -> Void)?) {
        self.draft = draft
        sound = draft.sound
        self.text = text
        _panel = panel
        self.endByHand = endByHand
    }

    private var waits: String? { sound.waits(text) }

    var body: some View {
        PolkaShelfRows {
            PolkaShelfIconButton(icon: sound.playing ? .pause : .play, title: playTitle, selected: sound.playing, unavailable: waits, saysSelected: false,
                                 action: sound.press)
                .accessibilityIdentifier("ml-draft-play")
            Spacer(minLength: 0)
            PolkaShelfIconButton(icon: .loop, title: text["polkaDraft.repeat"], selected: sound.repeating, unavailable: waits, action: sound.toggleRepeat)
            Spacer(minLength: 0)
            PolkaShelfHands(text: text, hands: sound.hands, apart: sound.handsApart, waits: waits, player: sound.player)
        } metronome: {
            PolkaShelfMetronome(text: text, settingsOpen: panel == .metronome, settings: { press(.metronome, open: panel == .metronome) })
        } middle: {
            PolkaShelfMiddle {
                if endByHand == nil { arrow(.back, "polkaDraft.previous", draft.neighbour(-1)) }
            } place: {
                row
            } forward: {
                if endByHand == nil { arrow(.forward, "polkaDraft.next", draft.neighbour(1)) }
            }
        } back: {
        } speed: {
            PolkaPieceTempo(text: text, tempo: sound.player.tempo, session: nil, unavailable: waits, open: $tempoOpen)
        } edge: {
            if let endByHand {
                edge(.keyboard, "polkaDraft.notes", selected: true, action: endByHand).accessibilityIdentifier("ml-draft-notes")
            } else {
                let open = panel?.changesTry == true
                edge(.swap, "polkaDraft.change", selected: open) { press(.change, open: open) }.accessibilityIdentifier("ml-draft-change")
            }
        }
    }

    private func edge(_ icon: PolkaIconName, _ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        PolkaShelfIconButton(icon: icon, title: text[title], selected: selected, unavailable: draft.row == nil ? text["polkaPiece.soundLoading.short"] : nil,
                             size: CGSize(width: PolkaShelfMeasure.edgeWidth, height: PolkaSize.reach), iconSize: PolkaMeasure.iconShelfQuiet, quiet: true, action: action)
    }

    private var playTitle: String {
        guard let row = draft.row else { return text["polkaPiece.listenPlace"] }
        return text.format(sound.playing ? "polkaDraft.pause" : "polkaDraft.play", row.title)
    }

    /// The panel of a button of the shelf, `open` now or not, closes or opens in the place of another.
    private func press(_ wanted: PolkaDraftScreen.Panel, open: Bool) {
        if !open { PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame) }
        panel = open ? nil : wanted
    }

    private func arrow(_ way: PolkaShelfArrow.Way, _ title: String, _ to: PolkaDraftRow?) -> some View {
        PolkaShelfArrow(way: way, title: text[title], leads: to.flatMap { row in row.number.map { (String($0), row.title) } },
                        why: to == nil ? text["polkaDraft.noFurther"] : nil) {
            PolkaSpeed.untilDrawn(PolkaSpeed.tap)
            draft.choose(to?.variant)
        }
    }

    // MARK: - The row that sounds

    @ViewBuilder private var row: some View {
        if let row = draft.row {
            PolkaPlaceBlock(place: Self.place(of: row, bars: draft.bars, text), spoken: text.format("polkaDraft.sounds", row.title),
                            panel: endByHand != nil ? nil : PolkaAction(title: text["polkaDraft.rows"]) {
                                PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
                                listOpen.toggle()
                            }, panelOpen: listOpen)
                .polkaPopover(isPresented: $listOpen, arrowEdge: .bottom) { PolkaDraftRowsList(draft: draft, text: text) { listOpen = false } }
        } else {
            PolkaPlaceBlock(place: .unknown, spoken: "")
        }
    }

    /// The row's name over its bars; a try the musician named keeps its number there, «проба 2 · 9–23».
    static func place(of row: PolkaDraftRow, bars: BarSpan?, _ text: UIText) -> PolkaPlaceBlock.Place {
        let bars = bars?.text ?? ""
        guard row.own, let number = row.number else { return .bars(name: row.title, bars: bars) }
        return .phrase(name: row.title, bars: text.format("polkaDraft.numbered", String(number), bars))
    }
}

/// The sheet's rows to choose from and, in a draft of an earlier version that has several, its other places.
private struct PolkaDraftRowsList: View {
    @ObservedObject var draft: PolkaDraft
    let text: UIText
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            ForEach(draft.rows) { row in
                PolkaChoiceRow(title: row.title, detail: row.detail, chosen: row.variant == draft.chosen, action: {
                    draft.choose(row.variant)
                    close()
                })
            }
            if draft.places.count > 1 {
                PolkaPanelHeading(title: text["polkaDraft.places"])
                ForEach(draft.places, id: \.id) { place in
                    let bars = BarSpan(place.firstBar, place.lastBar)
                    PolkaChoiceRow(title: bars.text, chosen: place.id == draft.place, action: {
                        Task { await draft.read(place: place.id) }
                        close()
                    })
                    .accessibilityLabel(bars.words(text))
                }
            }
        }
        .padding(PolkaSpace.sm)
        .frame(width: PolkaSize.panelWidth)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-draft-rows")
    }
}
