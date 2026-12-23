import SwiftUI

/// The place's panel (kit rules, «Лист на пюпитре»; brief 6.8.4 item 13; canvas PS-04), opened from the place's block on
/// the shelf: one level of rows 64 high between hairlines, with no second line of explanation (a row's footnote is
/// folded into its (i)). «+1 перед местом», a switch in a `control-border` frame (brief 4.4.3; it cannot act where the
/// place starts the piece, E-leadbar-1); «+1 после места» with what the place becomes as its value, «станет 5–9»
/// (brief 4.3.13; it cannot act at the piece's end or at the longest place, E-addbar-1, E-addbar-2); VoiceOver's
/// names are the same words, with the bars in words in the hints (kit, «Такты числами»); which hand sounds, where the piece's
/// notes hold the hands apart; «Назвать», only for a place that is the musician's own phrase or part (`name`, Andrei's
/// answer 8 of 21.12), which asks its name in the kit's dialog; the metronome, a switch and «›» to its panel (B-44; the
/// stage 3 plan's question 1), which needs no place; and «Снять место».
/// What is on here shows on the shelf as a chip while it is on (PolkaPieceShelf). In landscape it is a popover from the
/// block, in portrait the kit's panel from the bottom (PolkaPieceScreen); while it is open the place's edges in the
/// notes show their handles (`ScoreController.placeHandles`).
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

    /// Why a row of the place cannot act: the sound waits, or there is no place (the panel opened from a chip).
    private var waits: String? {
        session.soundWaits ?? PolkaNoPlaceLine.waits(selection.selection, text)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            leadBarRow
            PolkaRule(colour: PolkaColor.hair)
            addBarRow
            if session.handsApart {
                PolkaRule(colour: PolkaColor.hair)
                handsRow
            }
            PolkaRule(colour: PolkaColor.hair)
            metronomeRow
            if let name, let own = selection.selection.flatMap({ selection.phrases?.place(selected: $0.onset..<$0.end) }) {
                PolkaRule(colour: PolkaColor.hair)
                button(.pencil, text["polkaPiece.name"], value: own.name.isEmpty ? nil : own.name) { name(own) }
            }
            if selection.selection != nil {
                PolkaRule(colour: PolkaColor.hair)
                button(.x, text["polkaPiece.clear"]) { session.score.clearSelection() }
            }
        }
        .frame(width: popover ? min(PolkaSize.panelWidth, room ?? .infinity) : nil)
        .accessibilityIdentifier("ml-place-panel")
    }

    /// «+1 перед местом», VoiceOver's name too (kit: a name starts with the words on the screen; its hint says the bar
    /// in words, «Звучит с такта 9, место не меняется»): on only where it sounds a bar.
    private var leadBarRow: some View {
        let lead = selection.selection.flatMap { PolkaPieceSession.leadBar(before: $0.firstBar, in: session.player.barBeats) }
        let why = waits ?? (lead == nil ? text["polkaPiece.leadBar.atStart"] : nil)
        let title = text["polkaPiece.leadBar"]
        let note = text["polkaPiece.leadBar.note"]
        // The (i)'s footnote is VoiceOver's in the switch's hint, after what the switch does now (kit 21.12: «текст по
        // касанию и для VoiceOver»).
        let does = why ?? lead.map { text.format("polkaPiece.leadBar.hint", session.placeWords.spokenFrom($0)) }
        return PolkaPlacePanelRow(icon: .ctx, title: title, note: note, enabled: why == nil) {
            PolkaSwitch(isOn: Binding(get: { session.leadBar && lead != nil }, set: { on in
                if on != session.leadBar { session.toggleLeadBar() }
            }), name: title, hint: [does, note].compactMap { $0 }.joined(separator: ". "))
                .fixedSize()
                .polkaSwitchFrame()
                .disabled(why != nil)
        }
    }

    /// «+1 после места»: one bar at the place's end, its value what the place becomes («станет 5–9»); VoiceOver has
    /// the title as its name and the place in words in its hint («Место станет тактами 5–9»), not the numerals.
    @ViewBuilder private var addBarRow: some View {
        let title = text["polkaPiece.addBar"]
        let chosen = selection.selection
        let beats = session.player.barBeats
        let growth = chosen.flatMap { place in
            PolkaPieceSession.growth(of: place, beats: beats)
        }
        if waits == nil, let chosen, case .adds(let bar)? = growth {
            let becomes = beats.address(of: PolkaPieceSession.grown(chosen, by: bar, beats: beats), bars: chosen.firstBar...bar)
            button(.join, title, value: text.format("polkaPiece.addBar.becomes", becomes.text),
                   valueSpoken: "", hint: addedHint(becomes), action: session.addBar)
        } else {
            button(.join, title, unavailable: waits ?? cannotAdd(growth), action: session.addBar)
        }
    }

    /// Why «+1 после места» cannot act on a place that cannot grow; VoiceOver's hint, so in words.
    private func cannotAdd(_ growth: PolkaPieceSession.Growth?) -> String? {
        switch growth {
        case .atEnd?: text["polkaPiece.atEnd"]
        case .longest?: text.format("polkaPiece.addBar.longest", text.count("polkaPiece.barCount", ScoreSelection.mostBars))
        case .adds?, nil: nil
        }
    }

    /// What the place becomes, for VoiceOver (Andrei's answer 5 of 17.12): «место станет тактами 5–9», from a pickup or
    /// inside a bar «место станет с затакта по такт 9» (PS-04).
    private func addedHint(_ becomes: BarSpan) -> String {
        becomes.isWholeBars && becomes.bars.lowerBound > 0
            ? text.format("polkaPiece.addBar.hint", String(becomes.bars.lowerBound), String(becomes.bars.upperBound))
            : text.format("polkaPiece.addBar.hintFrom", becomes.words(text))
    }

    /// Which hand sounds (B-105).
    private var handsRow: some View {
        PolkaPlacePanelRow(icon: .hand, title: text["polkaPiece.hands.row"], enabled: session.soundWaits == nil) {
            PolkaSegments(name: text["polkaPiece.hands"], options: [
                PolkaOption(value: PlayerHands.left, title: text["polkaPiece.hands.left"]),
                PolkaOption(value: PlayerHands.both, title: text["polkaPiece.hands.both"]),
                PolkaOption(value: PlayerHands.right, title: text["polkaPiece.hands.right"]),
            ], selection: Binding(get: { session.hands }, set: { session.player.sound.hands = $0 }))
            .fixedSize()
            .polkaUnavailable(session.soundWaits)
        }
    }

    /// The metronome (brief 4.4.8; PS-04): its switch starts and stops it at once, with or without a place and while
    /// the sound still loads (it clicks on its own); «›» opens its panel (B-44).
    private var metronomeRow: some View {
        let title = text["polkaPiece.metronome"]
        return PolkaPlacePanelRow(icon: .metro, title: title) {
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

    /// A row that is one button: its icon, its name and, at its end, its value. `spoken` is VoiceOver's name where the
    /// row's is numerals; its hint then says the value in words, so the value is not read as written.
    private func button(_ icon: PolkaIconName, _ title: String, value: String? = nil, valueSpoken: String? = nil, hint: String = "",
                        unavailable: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            PolkaPlacePanelRow(icon: icon, title: title, enabled: unavailable == nil) {
                if let value { Text(value).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted) }
            }
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
        .polkaUnavailable(unavailable, hint: hint)
        .accessibilityLabel(title)
        .accessibilityValue(valueSpoken ?? value ?? "")
    }
}

/// A row of the place's panel, and of «Ритм» (PolkaRhythmPanel): 64 high, an icon of 22, its name in `label` and its control at its end. Its footnote
/// (`note`) is folded into an (i) beside the name: a touch shows it under the row, and VoiceOver has it as the
/// control's hint, so the (i) is not VoiceOver's.
struct PolkaPlacePanelRow<Control: View>: View {
    let icon: PolkaIconName
    let title: String
    var note: String?
    var enabled = true
    @ViewBuilder let control: () -> Control
    @State private var noteShown = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: PolkaSpace.md) {
                PolkaIcon(icon, size: PolkaMeasure.iconLarge).foregroundStyle(enabled ? PolkaColor.ink : PolkaColor.nodata)
                PolkaTitleAndDetail(title: title, detail: nil, enabled: enabled).accessibilityHidden(true)
                if let note { PolkaInfoButton(detail: note, shown: $noteShown) }
                Spacer(minLength: PolkaSpace.md)
                control()
            }
            .frame(minHeight: PolkaSize.reach)
            if noteShown, let note { PolkaInfoText(detail: note).padding(.bottom, PolkaSpace.md) }
        }
        .padding(.horizontal, PolkaSpace.sm)
    }
}
