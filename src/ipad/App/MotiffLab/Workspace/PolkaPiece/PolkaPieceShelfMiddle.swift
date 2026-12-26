import SwiftUI

/// The middle of the notes' shelf (kit rules, «Полка „Место в центре“»; canvas PS-01…PS-05, B-41, B-49): the place between
/// the arrows to the neighbouring own phrases (PolkaPhraseArrows). A place chosen goes by the own phrase or part it is
/// («тема», «Фраза 2», «Часть 3б») over its bars, else by its bars alone (`PlaceName`), with «^» to its panel and the
/// cross; none chosen, the own phrase or the line at the cursor stands there dashed and a touch takes it
/// (PolkaPlaceAtCursor), also while the piece sounds, the offer following the sound. While «Аккорды по кругу» or «Ритм без
/// высоты» is on, «звучат аккорды» or «звучит только ритм» is under the name, which VoiceOver hears after the place; with
/// both on the chords sound (`PlayerSound.request`), so it says them. It alone observes what follows the cursor, so a
/// phrase passed draws the middle again and not the rest of the shelf. The place's panel (PolkaPlacePanel) opens over it, a
/// popover (`placePanel`, the screen's); so does «Метка приёма» opened from that panel or from a sign's menu (`labelPicker`).
struct PolkaPieceShelfMiddle: View {
    let session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var arrows: PolkaPhraseArrows
    @ObservedObject var atCursor: PolkaPlaceAtCursor
    @ObservedObject var rhythm: PolkaRhythmModel
    @ObservedObject var chords: PolkaChordRound
    @Binding var placePanel: Bool
    @Binding var labelPicker: PolkaLabelPickerSource?
    let name: (PhrasePlace) -> Void

    init(session: PolkaPieceSession, placePanel: Binding<Bool>, labelPicker: Binding<PolkaLabelPickerSource?>,
         name: @escaping (PhrasePlace) -> Void) {
        self.session = session
        selection = session.score.selectionModel
        arrows = session.phrases.arrows
        atCursor = session.phrases.atCursor
        rhythm = session.tools.rhythm
        chords = session.tools.chords
        _placePanel = placePanel
        _labelPicker = labelPicker
        self.name = name
    }

    private var text: UIText { session.text }
    private var beats: BarBeats { session.player.barBeats }

    /// Whether the middle is as wide as a long name of the piece's phrases asks, over its PDF too.
    static func hasLongName(_ selection: SelectionModel, _ text: UIText) -> Bool {
        PolkaPlaceBlock.hasLongName((selection.phrases?.units ?? []).flatMap { unit in
            [PhrasePlace(unit: unit)] + unit.parts.map { PhrasePlace(unit: unit, part: $0) }
        }.map { $0.title(text) })
    }

    var body: some View {
        let hasLongName = Self.hasLongName(selection, text)
        PolkaShelfMiddle(hasLongName: hasLongName) {
            arrow(.back, text["polkaPiece.previous"], arrows.before)
        } place: {
            place(hasLongName)
                .polkaPopover(isPresented: Binding(get: { labelling || placePanel }, set: { if !$0 { closeOver() } }),
                              arrowEdge: .bottom, modal: labelling) {
                    if labelling, let catalogue = session.labels.catalogue {
                        PolkaPieceLabelPicker(session: session, catalogue: catalogue)
                    } else {
                        PolkaPlacePanel(session: session, name: name) { labelPicker = .place }
                    }
                }
        } forward: {
            arrow(.forward, text["polkaPiece.next"], arrows.after)
        }
    }

    /// «Метка приёма» stands over the place.
    private var labelling: Bool { labelPicker == .place }

    /// The popover over the place closed.
    private func closeOver() {
        if labelling { labelPicker = nil } else { placePanel = false }
    }

    /// An arrow with the number of the phrase it leads to; with none to go to it is dimmed and its touch says why. It waits
    /// while the sound loads (B-14), but not for a sound that could not.
    private func arrow(_ way: PolkaShelfArrow.Way, _ title: String, _ leads: PolkaPhraseArrows.Leads) -> some View {
        var to: (number: String, spoken: String)?
        var why: String?
        switch leads {
        case .to(let place): to = (place.number, place.spoken(in: beats, text))
        case .nowhere(let reason): why = reason
        }
        return PolkaShelfArrow(way: way, title: title, leads: to, why: why, unavailable: session.soundFailed ? nil : session.soundWaits) {
            arrows.go(after: way == .forward)
        }
    }

    @ViewBuilder private func place(_ hasLongName: Bool) -> some View {
        if let chosen = selection.selection {
            let words = session.phrases.words(of: chosen, titled: true)
            let state = chords.on ? text["polkaPiece.chords.chip"] : rhythm.alone ? text["polkaPiece.rhythm.alone.chip"] : nil
            let spoken = text.format("polkaPiece.place.spoken", session.phrases.place?.spoken(in: beats, text) ?? session.address(of: chosen).words(text))
            PolkaPlaceBlock(place: words.own ? .phrase(name: words.name, bars: words.bars) : .bars(name: words.name, bars: words.bars),
                            spoken: [spoken, state].compactMap { $0 }.joined(separator: ", "),
                            clear: PolkaAction(title: text["polkaPiece.clear"]) { session.score.clearSelection() },
                            panel: PolkaAction(title: text["polkaPiece.place.open"], perform: togglePanel),
                            panelOpen: placePanel, state: state, hasLongName: hasLongName)
        } else {
            switch atCursor.found {
            case .place(let found):
                offered(found, hasLongName)
            case .nothing where session.score.shown && (session.ready || session.soundFailed):
                let none = text["polkaPiece.strip.noPlace"]
                PolkaPlaceBlock(place: .words(none), spoken: none, hasLongName: hasLongName)
            case .nothing, .reading:
                PolkaPlaceBlock(place: .unknown, spoken: "", hasLongName: hasLongName)
            }
        }
    }

    /// The phrase or the line at the cursor, to take in work: exactly what its words say.
    private func offered(_ found: PolkaPlaceAtCursor.Place, _ hasLongName: Bool) -> some View {
        let name, bars, spoken: String
        let own: Bool
        switch found {
        case .phrase(let phrase):
            (name, bars, own) = (phrase.title(text), phrase.address(in: beats).text, true)
            spoken = phrase.spoken(in: beats, text)
        case .line(let ticks):
            let address = beats.address(of: ticks)
            (name, bars, own) = (text.format("polkaPiece.line", address?.text ?? ""), "", false)
            spoken = text.format("polkaPiece.line.spoken", address?.words(text) ?? "")
        }
        return PolkaPlaceBlock(place: .offered(name: name, bars: bars, own: own),
                               spoken: text.format("polkaPiece.place.take", spoken),
                               take: { session.offers.noPlace.choose(found.ticks) }, hasLongName: hasLongName)
    }

    private func togglePanel() {
        if !placePanel { PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame) }
        placePanel.toggle()
    }
}

/// What stands at the left of the first arrow (kit rules, «Полка»: «знак «+1 перед местом», пока он включён, и значок метки, если
/// у выбранного места метка уже есть; пусто, если их нет»; canvas PS-04, T-01), silent and sounding alike, in one room as
/// wide empty as full, so nothing beside it ever moves (PolkaShelfLayout). «+1 перед местом» opens the place's panel, where it
/// is turned off, «Метка» the place's labels (PolkaPieceLabelButton). While the place's notes are hidden their hints stand
/// there alone (PolkaHiddenHintsButton, B-09).
struct PolkaPieceShelfSlot: View {
    enum Item: Equatable {
        case hints, leadBar, label
    }

    /// What stands there for a place chosen (`placed`), in order; nothing with none.
    nonisolated static func items(placed: Bool, hidden: Bool, leadBar: Bool, labelled: Bool) -> [Item] {
        guard placed else { return [] }
        if hidden { return [.hints] }
        return (leadBar ? [.leadBar] : []) + (labelled ? [.label] : [])
    }

    /// What stands in each place of `room` from the left, nil where one is empty, and how wide a place is: «+1 перед местом» and
    /// at the arrow the label, each in a place of its own, so neither moves as the other comes or goes: whole, or a touch
    /// target wide where the room is narrow. Narrower still there is one place, of the bar before, which is heard, as the
    /// labels are in the place's panel too (E-shelf26-13), but of the label while «Метка приёма» hangs from it (`open`).
    nonisolated static func places(_ items: [Item], in room: CGFloat, open: Bool) -> (signs: [Item?], width: CGFloat) {
        if items == [.hints] { return ([.hints], PolkaSize.reach) }
        for width in [PolkaSize.reach, PolkaSize.touchMin] where 2 * width <= room {
            return ([Item.leadBar, .label].map { items.contains($0) ? $0 : nil }, width)
        }
        return ([open ? .label : items.first], PolkaSize.reach)
    }

    let session: PolkaPieceSession
    @ObservedObject var hiding: PolkaHiddenNotes
    @ObservedObject var labels: PolkaPieceLabelsModel
    @ObservedObject var selection: SelectionModel
    let leadBar: Bool
    @Binding var labelPicker: PolkaLabelPickerSource?
    let openPlace: () -> Void
    /// The room the shelf gives it, the same whatever stands there.
    @State private var room = PolkaSize.reach

    init(session: PolkaPieceSession, leadBar: Bool, labelPicker: Binding<PolkaLabelPickerSource?>, openPlace: @escaping () -> Void) {
        self.session = session
        hiding = session.tools.hiding
        labels = session.labels
        selection = session.score.selectionModel
        self.leadBar = leadBar
        _labelPicker = labelPicker
        self.openPlace = openPlace
    }

    private var text: UIText { session.text }
    /// «Метка приёма» hangs from the label's sign, which then stays though its last label is taken off.
    private var open: Bool { labelPicker == .sign }
    private var names: [String] { labels.places.names(at: session.labels.placeTicks) }

    var body: some View {
        let labelled = labels.catalogue != nil && (open || !names.isEmpty)
        let items = Self.items(placed: selection.selection != nil, hidden: hiding.hidden, leadBar: leadBar, labelled: labelled)
        let places = Self.places(items, in: room, open: open)
        HStack(spacing: 0) {
            ForEach(places.signs.indices, id: \.self) { sign(places.signs[$0], width: places.width).frame(width: places.width) }
        }
        .frame(minWidth: PolkaSize.reach, idealWidth: PolkaSize.reach, maxWidth: 2 * PolkaSize.reach, alignment: .trailing)
        .frame(height: PolkaSize.reach)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { room = $0 }
        // Gone from the shelf as the notes are hidden, the sign takes its popover along: it never opens later by itself.
        .onChange(of: hiding.hidden) { _, hidden in if hidden, open { labelPicker = nil } }
    }

    @ViewBuilder private func sign(_ item: Item?, width: CGFloat) -> some View {
        switch item {
        case .hints:
            PolkaHiddenHintsButton(hiding: hiding, rhythm: session.tools.rhythm, text: text, soundWaits: session.soundWaits)
        case .leadBar:
            PolkaShelfIconButton(icon: .ctx, title: text["polkaPiece.leadBar.chip"], hint: text["polkaPiece.place.open"], selected: true,
                                 pointerHint: text["polkaPiece.leadBar"], size: CGSize(width: width, height: PolkaSize.reach)) {
                PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
                openPlace()
            }
            .accessibilityIdentifier("ml-lead-bar-chip")
        case .label:
            if let catalogue = labels.catalogue {
                PolkaPieceLabelButton(session: session, catalogue: catalogue, names: names, width: width,
                                      open: Binding(get: { open }, set: { labelPicker = $0 ? .sign : nil }))
            }
        case nil:
            Color.clear
        }
    }
}
