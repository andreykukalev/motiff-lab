import SwiftUI

/// The shelf of a draft's sheet (canvas DR-21, DR-22; brief 4.10.6), by the notes' layout (PolkaShelfRows) and of its controls: the sound,
/// «Повтор», the hands and the metronome; in the middle the row that sounds between the arrows to the rows over and under
/// it, whose frame opens the list of the rows, or the two compared; then «Сравнить», the tempo, «Изменить пробу» and the assistant. It observes the sound's few states, not its position.
struct PolkaDraftShelf: View {
    @ObservedObject var draft: PolkaDraft
    @ObservedObject private var sound: PolkaDraftSound
    let text: UIText
    @Binding var panel: PolkaDraftScreen.Panel?
    /// Back to the rows, while the notes of the row chosen are changed by hand (B-31): the row stays then without the arrows, and what needs the other rows gives the sheet back first.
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
        PolkaShelfRows(draft: true) {
            PolkaShelfIconButton(icon: sound.playing ? .pause : .play, title: playTitle, selected: sound.playing, unavailable: waits, saysSelected: false,
                                 plate: true, action: sound.press)
                .accessibilityIdentifier("ml-draft-play")
            Spacer(minLength: 0)
            PolkaShelfIconButton(icon: .loop, title: text["polkaDraft.repeat"], selected: sound.repeating, unavailable: waits, plate: true, action: sound.toggleRepeat)
            Spacer(minLength: 0)
            PolkaShelfHands(text: text, hands: sound.hands, apart: sound.handsApart, waits: waits, player: sound.player)
        } metronome: {
            PolkaShelfMetronome(text: text, settingsOpen: panel == .metronome, settings: { press(.metronome, open: panel == .metronome) })
        } middle: {
            Group {
                if let asked = draft.choice.asks(of: draft.rows), let written = asked.beside {
                    PolkaShelfMiddle(whole: true) {
                    } place: {
                        PolkaDraftPair(written: written, made: asked.row, turns: asked.turns, text: text, listOpen: listOpen, list: toggleList)
                    } forward: {
                    }
                } else {
                    PolkaShelfMiddle {
                        if arrows { arrow(.back, "polkaDraft.previous", draft.neighbour(-1)) }
                    } place: {
                        row
                    } forward: {
                        if arrows { arrow(.forward, "polkaDraft.next", draft.neighbour(1)) }
                    }
                }
            }
            .polkaPopover(isPresented: $listOpen, arrowEdge: .bottom) { PolkaDraftRowsList(draft: draft, text: text) { listOpen = false } }
        } back: {
            PolkaDraftComparePlate(draft: draft, text: text, endByHand: endByHand)
        } speed: {
            PolkaPieceTempo(text: text, tempo: sound.player.tempo, session: nil, unavailable: waits, open: $tempoOpen)
        } edge: {
            let asks = panel == .assistant
            if let endByHand {
                edge(.keyboard, "polkaDraft.notes", selected: true, action: endByHand).accessibilityIdentifier("ml-draft-notes")
            } else {
                let open = panel?.changesTry == true
                edge(.swap, "polkaDraft.change", selected: open, unavailable: unchangeable) { press(.change, open: open) }.accessibilityIdentifier("ml-draft-change")
            }
            edge(.ask, "polkaPiece.assistant", selected: asks) {
                endByHand?()
                press(.assistant, open: asks)
            }
            .accessibilityIdentifier("ml-draft-assistant")
        }
    }

    private func edge(_ icon: PolkaIconName, _ title: String, selected: Bool, unavailable: String? = nil, action: @escaping () -> Void) -> some View {
        PolkaShelfIconButton(icon: icon, title: text[title], selected: selected, unavailable: unavailable,
                             size: CGSize(width: PolkaSize.shelfIcon, height: PolkaSize.reach), iconSize: PolkaMeasure.iconShelfQuiet, quiet: true, action: action)
    }

    /// Why the row chosen cannot be changed: it is not there yet, or it is no try of the draft.
    private var unchangeable: String? {
        guard let row = draft.row else { return text["polkaPiece.soundLoading.short"] }
        return row.heard ? text["polkaDraft.change.heard"] : row.offered ? text["polkaDraft.change.offered"] : nil
    }

    /// The arrows to the rows beside the one that sounds: not while its notes are changed (B-31), nor beside what is only offered (B-50, DR-14).
    private var arrows: Bool { endByHand == nil && draft.row?.offered != true }

    private var playTitle: String {
        guard let row = draft.row else { return text["polkaPiece.listenPlace"] }
        if draft.choice.comparing { return text[sound.playing ? "polkaDraft.compare.pause" : "polkaDraft.compare.play"] }
        return text.format(sound.playing ? "polkaDraft.pause" : "polkaDraft.play", row.title)
    }

    private func toggleList() {
        PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
        endByHand?()
        listOpen.toggle()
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
                            panel: PolkaAction(title: text["polkaDraft.rows"], perform: toggleList), panelOpen: listOpen)
        } else {
            PolkaPlaceBlock(place: .unknown, spoken: "")
        }
    }

    /// The row's name over its bars; a try the musician named keeps its number there, «проба 2 · 9–23», and so does an accompaniment, over the
    /// size it is in, «проба 3 · 8 × 4/4».
    static func place(of row: PolkaDraftRow, bars: BarSpan?, _ text: UIText) -> PolkaPlaceBlock.Place {
        let bars = row.accompaniment == nil ? bars?.text ?? "" : row.size
        guard row.kept, let number = row.number, row.own || row.accompaniment != nil else { return .bars(name: row.title, bars: bars) }
        guard row.own else { return .bars(name: row.title, bars: text.format("polkaDraft.numbered", String(number), bars)) }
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
