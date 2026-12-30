import SwiftUI

/// The place's panel (kit rules, «Лист на пюпитре» and «Полка „Место в центре“», 23.12; brief 6.8.4 item 13; canvas
/// PS-04), opened by «^» of the place in the shelf's middle: one level of rows 64 high between hairlines, and under them two buttons side by
/// side. «Метка приёма», the way to the place's first label, with the labels it has under its name (`label`).
/// «+1 перед местом», a switch in a `control-border` frame (brief 4.4.3), dimmed where the place starts the piece,
/// which its second line says (E-leadbar-1). «+1 после места» with what the place becomes in its second line, «место
/// станет 0.3–5», and the button that names the result, «До 5.» (brief 4.3.13); at the piece's end or at the longest
/// place there is no button and the second line says why (E-addbar-1, E-addbar-2). VoiceOver has the row's name on its
/// control, with the bars in words in the hints (kit, «Такты числами»). «Отсчёт», one switch for every piece
/// (PolkaCountInRow). «Фраза», the place made a phrase or taken away as one, or why it cannot be (PolkaPlacePhraseRow).
/// «Назвать», «Изменить имя» where it has one (`name`), which asks the place's name in the kit's dialog, a phrase's or a
/// part's own, any other place's with its bookmark (#1440), the panel's main button where no phrase can be made; and «Снять место». The hand that sounds and the metronome are on the shelf, not
/// here. It is a popover over the shelf's middle (PolkaPieceShelfMiddle); while it
/// is open the place's edges in the notes show their handles (`ScoreController.placeHandles`).
struct PolkaPlacePanel: View {
    /// How far from the middle of the screen its popover, over the middle of the shelf, reaches to either side
    /// (PolkaPopoverLayer: the kit's `sm` round its content), for what must stand beside it: the notices.
    static let popoverReach = PolkaSize.panelWidth / 2 + PolkaSpace.sm

    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var labels: PolkaPieceLabelsModel
    /// «Назвать»: asks the place's name, of an own phrase or part its own, of any other place its bookmark's.
    let name: (PolkaPieceDialog) -> Void
    /// «Поставить» of «Метка приёма»: opens it over the shelf in place of this panel.
    let label: () -> Void
    @Environment(\.polkaPopoverWidth) private var room

    init(session: PolkaPieceSession, name: @escaping (PolkaPieceDialog) -> Void, label: @escaping () -> Void) {
        self.session = session
        selection = session.score.selectionModel
        labels = session.labels
        self.name = name
        self.label = label
    }

    private var text: UIText { session.text }

    /// Why a row of the place cannot act: the sound waits, or there is no place (as the panel goes with it).
    private var waits: String? {
        session.soundWaits ?? PolkaNoPlaceLine.waits(selection.selection, text)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if labels.catalogue != nil {
                labelRow
                PolkaRule(colour: PolkaColor.hair)
            }
            leadBarRow
            PolkaRule(colour: PolkaColor.hair)
            addBarRow
            PolkaRule(colour: PolkaColor.hair)
            PolkaCountInRow(tempo: session.player.tempo, text: text)
            if let chosen = selection.selection {
                let phrase = asPhrase(chosen)
                if let phrase {
                    PolkaRule(colour: PolkaColor.hair)
                    PolkaPlacePhraseRow(place: phrase, text: text, make: { session.phrases.make(chosen) }, remove: session.phrases.remove)
                }
                PolkaRule(colour: PolkaColor.hair)
                HStack(spacing: PolkaSpace.sm) {
                    let named = !session.phrases.nameGiven(to: chosen).isEmpty
                    foot(.pencil, text[named ? "polkaPiece.name.change" : "polkaPiece.name"], main: phrase?.refusal(text) != nil) {
                        name(session.phrases.bookmarks.asking(chosen))
                    }
                    foot(.x, text["polkaPiece.clear"]) { session.score.clearSelection() }
                }
                .padding(.horizontal, PolkaSpace.sm)
                .padding(.top, PolkaSpace.md)
            }
        }
        // The kit's panel's width, or the screen's where that is narrower.
        .frame(width: min(PolkaSize.panelWidth, room ?? .infinity))
        // A container of its own, else its id takes the place of the rows' (as PolkaToolsPanel).
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-place-panel")
    }

    /// What the place is to the phrases; nil on a view only shown, whose piece has none.
    private func asPhrase(_ chosen: ScoreSelection) -> PolkaPlacePhrase? {
        guard let phrases = selection.phrases, session.score.piece?.shownOnly == false else { return nil }
        return PolkaPlacePhrase(of: chosen.onset..<chosen.end, among: phrases.units)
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

    /// «Метка приёма»: «своё слово об этом месте», or the labels the place has, and «Поставить». It needs no sound.
    private var labelRow: some View {
        let title = text["polkaPiece.label.title"]
        let put = text["polkaPiece.label.put"]
        let names = labels.places.names(at: session.labels.placeTicks)
        let detail = names.isEmpty ? text["polkaPiece.label.own"] : PolkaLabelWords.sign(names)
        return PolkaPlacePanelRow(sign: .icon(.mtag), title: title, detail: detail, byHand: !names.isEmpty) {
            Button(put) {
                PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
                label()
            }
            .buttonStyle(.polka(.normal))
            .fixedSize()
            .accessibilityLabel(title)
            .accessibilityInputLabels([title, put])
            .accessibilityValue(names.joined(separator: ", "))
            .accessibilityHint(names.isEmpty ? detail : "")
            .accessibilityIdentifier("ml-place-label")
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

    /// A button at the panel's foot (PS-04): its icon and its words, as wide as its neighbour; `main`, black.
    private func foot(_ icon: PolkaIconName, _ title: String, main: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: PolkaSpace.sm) {
                PolkaIcon(icon, size: PolkaMeasure.iconSmall).accessibilityHidden(true)
                Text(title)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.polka(main ? .main : .normal))
    }
}

/// A row of the place's panel, and of «Ритм» (PolkaRhythmPanel): 64 high, an icon of 22, its name in `label` over a
/// second line where it has one (`detail`, what it makes or why it cannot act), and its control at its end, or under its
/// words where an accessibility size of the text leaves them no room beside it (E-row-4). Its footnote
/// (`note`) is folded into an (i) beside the name: a touch shows it under the row, and VoiceOver has it as the
/// control's hint, so the (i) is not VoiceOver's.
struct PolkaPlacePanelRow<Control: View>: View {
    let sign: PolkaMoreItem.Sign
    let title: String
    var detail: String?
    /// The detail is the musician's own words.
    var byHand = false
    var note: String?
    var enabled = true
    @ViewBuilder let control: () -> Control
    @State private var noteShown = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Group {
                if typeSize.isAccessibilitySize {
                    ViewThatFits(in: .horizontal) {
                        beside
                        VStack(alignment: .trailing, spacing: PolkaSpace.sm) {
                            words.frame(maxWidth: .infinity, alignment: .leading)
                            control()
                        }
                    }
                } else {
                    beside
                }
            }
            .padding(.vertical, PolkaSpace.sm)
            .frame(minHeight: PolkaSize.reach)
            if noteShown, let note { PolkaInfoText(detail: note).padding(.bottom, PolkaSpace.md) }
        }
        .padding(.horizontal, PolkaSpace.sm)
    }

    private var beside: some View {
        HStack(spacing: PolkaSpace.md) {
            words
            Spacer(minLength: PolkaSpace.md)
            control()
        }
    }

    private var words: some View {
        HStack(spacing: PolkaSpace.md) {
            sign.drawn(PolkaMeasure.iconLarge).foregroundStyle(enabled ? PolkaColor.ink : PolkaColor.nodata)
            PolkaTitleAndDetail(title: title, detail: detail, byHand: byHand, enabled: enabled).accessibilityHidden(true)
            if let note { PolkaInfoButton(detail: note, shown: $noteShown) }
        }
    }
}
