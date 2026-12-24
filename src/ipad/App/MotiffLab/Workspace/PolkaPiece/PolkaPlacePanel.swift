import SwiftUI

/// The place's panel (kit rules, «Лист на пюпитре» and «Семь правок», 23.12; brief 6.8.4 item 13; canvas PS-04), opened
/// from the place's block on the shelf: one level of rows 64 high between hairlines, and under them two buttons side by
/// side. «+1 перед местом», a switch in a `control-border` frame (brief 4.4.3), dimmed where the place starts the piece,
/// which its second line says (E-leadbar-1). «+1 после места» with what the place becomes in its second line, «место
/// станет 0.3–5», and the button that names the result, «До 5.» (brief 4.3.13); at the piece's end or at the longest
/// place there is no button and the second line says why (E-addbar-1, E-addbar-2). VoiceOver has the row's name on its
/// control, with the bars in words in the hints (kit, «Такты числами»). «Отсчёт», one switch for every piece
/// (PolkaCountInRow). The metronome, a switch and «›» to its panel
/// (B-44), which needs no place. «Назвать», only for a place that is the musician's own phrase or part (`name`), which
/// asks its name in the kit's dialog, and «Снять место». The hand that sounds is on the shelf, not here.
/// In landscape it is a popover from the block, in portrait the kit's panel from the bottom (PolkaPieceScreen); while it
/// is open the place's edges in the notes show their handles (`ScoreController.placeHandles`).
struct PolkaPlacePanel: View {
    /// How far from the screen's left side its popover reaches (PolkaPopoverLayer: the kit's `sm` from the side and
    /// round its content), for what must stand beside it: the notices.
    static let popoverReach = PolkaSize.panelWidth + PolkaSpace.sm + PolkaSpace.sm + PolkaSpace.sm

    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    /// In a popover it has the kit's panel's width, or the screen's where that is narrower; in a panel the panel's.
    let popover: Bool
    /// «Назвать»: asks the name of the own phrase or part the place is.
    var name: ((PhrasePlace) -> Void)?
    /// Opens the metronome's panel (B-44) from its row.
    let metronomePanel: () -> Void
    @ObservedObject private var metronome = Metronome.shared
    @Environment(\.polkaPopoverWidth) private var room

    init(session: PolkaPieceSession, popover: Bool, name: ((PhrasePlace) -> Void)? = nil, metronomePanel: @escaping () -> Void) {
        self.session = session
        selection = session.score.selectionModel
        self.popover = popover
        self.name = name
        self.metronomePanel = metronomePanel
    }

    private var text: UIText { session.text }

    /// Why a row of the place cannot act: the sound waits, or there is no place (as the panel goes with it).
    private var waits: String? {
        session.soundWaits ?? PolkaNoPlaceLine.waits(selection.selection, text)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            leadBarRow
            PolkaRule(colour: PolkaColor.hair)
            addBarRow
            PolkaRule(colour: PolkaColor.hair)
            PolkaCountInRow(tempo: session.player.tempo, text: text)
            PolkaRule(colour: PolkaColor.hair)
            metronomeRow
            if let chosen = selection.selection {
                PolkaRule(colour: PolkaColor.hair)
                HStack(spacing: PolkaSpace.sm) {
                    if let name, let own = selection.phrases?.place(selected: chosen.onset..<chosen.end) {
                        foot(.pencil, text["polkaPiece.name"]) { name(own) }
                    }
                    foot(.x, text["polkaPiece.clear"]) { session.score.clearSelection() }
                }
                .padding(.horizontal, PolkaSpace.sm)
                .padding(.top, PolkaSpace.md)
            }
        }
        .frame(width: popover ? min(PolkaSize.panelWidth, room ?? .infinity) : nil)
        // A container of its own, else its id takes the place of the rows' (as PolkaToolsPanel).
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-place-panel")
    }

    /// «+1 перед местом», VoiceOver's name too (kit: a name starts with the words on the screen; its hint says the bar
    /// in words, «Звучит с такта 9, место не меняется»): on only where it sounds a bar.
    private var leadBarRow: some View {
        let lead = selection.selection.flatMap { PolkaPieceSession.leadBar(before: $0.firstBar, in: session.player.barBeats) }
        let starts = waits == nil && lead == nil ? text["polkaPiece.leadBar.atStart"] : nil
        let why = waits ?? starts
        let title = text["polkaPiece.leadBar"]
        let note = text["polkaPiece.leadBar.note"]
        // The (i)'s footnote is VoiceOver's in the switch's hint, after what the switch does now (kit 21.12: «текст по
        // касанию и для VoiceOver»).
        let does = why ?? lead.map { text.format("polkaPiece.leadBar.hint", session.placeWords.spokenFrom($0)) }
        return PolkaPlacePanelRow(sign: .icon(.ctx), title: title, detail: starts, note: why == nil ? note : nil, enabled: why == nil) {
            PolkaSwitch(isOn: Binding(get: { session.leadBar && lead != nil }, set: { on in
                if on != session.leadBar { session.toggleLeadBar() }
            }), name: title, hint: [does, note].compactMap { $0 }.joined(separator: ". "))
                .fixedSize()
                .polkaSwitchFrame()
                .disabled(why != nil)
        }
    }

    /// «+1 после места»: the place to the end of the next bar. Its button is «До 5.» on the screen; VoiceOver has the
    /// row's title as its name and the place in words in its hint («Место станет тактами 5–9»), not the numerals.
    @ViewBuilder private var addBarRow: some View {
        let title = text["polkaPiece.addBar"]
        let chosen = selection.selection
        let beats = session.player.barBeats
        let growth = chosen.flatMap { place in
            PolkaPieceSession.growth(of: place, beats: beats)
        }
        if waits == nil, let chosen, case .adds(let bar)? = growth {
            let becomes = beats.address(of: PolkaPieceSession.grown(chosen, by: bar, beats: beats), bars: chosen.firstBar...bar)
            let result = text.format("polkaPiece.addBar.upTo", BarSpan(bar, bar).text)
            PolkaPlacePanelRow(sign: .icon(.plus), title: title, detail: text.format("polkaPiece.addBar.becomes", becomes.text)) {
                Button(result, action: session.addBar)
                    .buttonStyle(.polka(.normal))
                    .fixedSize()
                    .accessibilityLabel(title)
                    .accessibilityInputLabels([title, result])
                    .accessibilityHint(addedHint(becomes))
            }
        } else {
            let cannot = waits == nil ? cannotAdd(growth, chosen) : nil
            PolkaPlacePanelRow(sign: .icon(.plus), title: title, detail: cannot?.shown, enabled: false) { EmptyView() }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(title)
                .accessibilityAddTraits(.isButton)
                .polkaUnavailable(waits ?? cannot?.spoken ?? "")
        }
    }

    /// Why «+1 после места» cannot act on a place that cannot grow: on the screen with bars in numerals, to VoiceOver in
    /// words.
    private func cannotAdd(_ growth: PolkaPieceSession.Growth?, _ place: ScoreSelection?) -> (shown: String, spoken: String)? {
        switch growth {
        case .atEnd?:
            return (text["polkaPiece.atEnd"], text["polkaPiece.atEnd"])
        case .longest?:
            let words = place.map { session.address(of: $0).text } ?? ""
            return (text.format("polkaPiece.addBar.longest", words),
                    text.format("polkaPiece.addBar.longest", text.count("polkaPiece.barCount", ScoreSelection.mostBars)))
        case .adds?, nil:
            return nil
        }
    }

    /// What the place becomes, for VoiceOver (Andrei's answer 5 of 17.12): «место станет тактами 5–9», from a pickup or
    /// inside a bar «место станет с затакта по такт 9» (PS-04).
    private func addedHint(_ becomes: BarSpan) -> String {
        becomes.isWholeBars && becomes.bars.lowerBound > 0
            ? text.format("polkaPiece.addBar.hint", String(becomes.bars.lowerBound), String(becomes.bars.upperBound))
            : text.format("polkaPiece.addBar.hintFrom", becomes.words(text))
    }

    /// The metronome (brief 4.4.8; PS-04): its switch starts and stops it at once, with or without a place and while
    /// the sound still loads (it clicks on its own); «›» opens its panel (B-44).
    private var metronomeRow: some View {
        let title = text["polkaPiece.metronome"]
        return PolkaPlacePanelRow(sign: .icon(.metro), title: title) {
            HStack(spacing: 0) {
                PolkaSwitch(isOn: Binding(get: { metronome.running }, set: { on in
                    if on != metronome.running { metronome.toggle() }
                }), name: title, hint: nil)
                    .fixedSize()
                    .polkaSwitchFrame()
                Button(action: metronomePanel) {
                    PolkaIcon(.right, size: PolkaMeasure.iconSmall)
                        .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                }
                .buttonStyle(PolkaPressStyle(cornerRadius: PolkaSize.touchMin / 2))
                .help(text["polkaPiece.metronome.open"])
                .accessibilityLabel(text["polkaPiece.metronome.open"])
            }
        }
    }

    /// A button at the panel's foot (PS-04): its icon and its words, as wide as its neighbour.
    private func foot(_ icon: PolkaIconName, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: PolkaSpace.sm) {
                PolkaIcon(icon, size: PolkaMeasure.iconSmall).accessibilityHidden(true)
                Text(title)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.polka(.normal))
    }
}

/// A row of the place's panel, and of «Ритм» (PolkaRhythmPanel): 64 high, an icon of 22, its name in `label` over a
/// second line where it has one (`detail`, what it makes or why it cannot act), and its control at its end. Its footnote
/// (`note`) is folded into an (i) beside the name: a touch shows it under the row, and VoiceOver has it as the
/// control's hint, so the (i) is not VoiceOver's.
struct PolkaPlacePanelRow<Control: View>: View {
    let sign: PolkaMoreItem.Sign
    let title: String
    var detail: String?
    var note: String?
    var enabled = true
    @ViewBuilder let control: () -> Control
    @State private var noteShown = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: PolkaSpace.md) {
                sign.drawn(PolkaMeasure.iconLarge).foregroundStyle(enabled ? PolkaColor.ink : PolkaColor.nodata)
                PolkaTitleAndDetail(title: title, detail: detail, enabled: enabled).accessibilityHidden(true)
                if let note { PolkaInfoButton(detail: note, shown: $noteShown) }
                Spacer(minLength: PolkaSpace.md)
                control()
            }
            .padding(.vertical, PolkaSpace.sm)
            .frame(minHeight: PolkaSize.reach)
            if noteShown, let note { PolkaInfoText(detail: note).padding(.bottom, PolkaSpace.md) }
        }
        .padding(.horizontal, PolkaSpace.sm)
    }
}
