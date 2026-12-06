import SwiftUI

/// The selection's actions on the bottom shelf (v1.11 plan item 2, the lead's decision 6): what the menu over the selection
/// offered, now on the shelf beside Play and Цикл rather than over the next system, each its icon and its word: Фокус,
/// Черновик (v1.1, none on a draft's view), Аппликатура (v1.10) and Инсайты (none for a passage without notes), then «Ещё…»
/// with Заметка, Закладка, «Вся фраза», Спросить, «Начать фразу здесь» and «Что не так?», and Clear selection. The piano
/// roll is the shelf's own (Andrei's 0.8 test, finding 7). The cards they open (a note, a bookmark, the fingering, the
/// assistant) open at the selection as before (`SelectionCard`). Where the shelf has no room, the actions go into «Ещё…»
/// from the last (`shown`): Инсайты first, which the bar has too, Фокус last (E-shelf-2). It holds only what applies and
/// what works where it is: on a view only to be shown, Фокус, Черновик and Аппликатура (`offered`).
struct SelectionActions: View {
    @ObservedObject var score: ScoreController
    @ObservedObject var selectionModel: SelectionModel
    @ObservedObject var focusModel: FocusModel
    @ObservedObject var penModel: PenModel
    @ObservedObject var marksModel: MarksModel
    /// «Что не так?» in «Ещё…» (v1.6 c-14b3): the marks of notes read from a PDF.
    @ObservedObject var checkModel: CheckModel
    @ObservedObject var player: Player
    @ObservedObject var contents: ContentsController
    let text: UIText
    @Binding var insightsOpen: Bool
    /// «Черновик» (v1.1, ADR 0034): the «В черновик» sheet for the passage; nil where the notes shown are a draft's.
    let toDraft: (() -> Void)?
    /// On a view only to be shown (Notes or a draft over the piece, v1.1): only what works there (`offered`).
    let viewOnly: Bool
    /// The guitar version on the page (v1.9 и-1): no Note there (`offered`) and no piano fingering.
    let onGuitar: Bool
    /// How many of `actions` stand on the shelf; the rest are in «Ещё…» (the shelf's `Pill` chooses by its room).
    var shown = Int.max
    @EnvironmentObject private var settings: DeviceSettings
    @EnvironmentObject private var assistant: AssistantController

    /// The actions that stand on the shelf with their words while there is room, in their order.
    enum Action: Hashable { case focus, draft, fingering, insights }

    /// The other items, as the menu offered them: Note and Bookmark, Insights over notes, and More. On a view only to be
    /// shown, none of them, as music-core refuses them there (v1.1). On the guitar's notes no Note: margin notes are the
    /// piano's notes' marks and hidden there, as the Pen is off there (E-guitar-10, v1.9 и-1).
    enum Item { case note, bookmark, insights, more }

    /// Whether «Аппликатура» is offered (v1.10): over notes on the piano's, a view only shown and a draft included (there
    /// the suggestion is only shown, `FingeringModel.Keeping`); a guitar version's fingers are the guitar's.
    static func offersFingering(notes: Bool, guitar: Bool) -> Bool {
        notes && !guitar
    }

    static func offered(viewOnly: Bool, notes: Bool, guitar: Bool) -> [Item] {
        guard !viewOnly else { return [] }
        let items: [Item] = notes ? [.note, .bookmark, .insights, .more] : [.note, .bookmark, .more]
        return guitar ? items.filter { $0 != .note } : items
    }

    /// The shelf's actions for this selection, in their order (Фокус not while the Pen writes, as the menu had it).
    static func actions(offered: [Item], penOn: Bool, draft: Bool, fingering: Bool) -> [Action] {
        var actions: [Action] = penOn ? [] : [.focus]
        if draft { actions.append(.draft) }
        if fingering { actions.append(.fingering) }
        if offered.contains(.insights) { actions.append(.insights) }
        return actions
    }

    /// How many actions this selection has: the shelf tries each count down from it.
    var count: Int { actions.count }

    /// The same actions, `count` of them on the shelf.
    func showing(_ count: Int) -> SelectionActions {
        var actions = self
        actions.shown = count
        return actions
    }

    var body: some View {
        let actions = self.actions
        HStack(spacing: CGFloat.ds("s-1")) {
            ForEach(actions.prefix(shown), id: \.self) { item($0) }
            if hasMore(actions) {
                more(Array(actions.dropFirst(shown)))
            }
            ClearSelectionButton(score: score, text: text)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["menu.label"])
    }

    private var notes: Bool { !(selectionModel.selection?.noteIds.isEmpty ?? true) }

    private var offered: [Item] { Self.offered(viewOnly: viewOnly, notes: notes, guitar: onGuitar) }

    private var actions: [Action] {
        Self.actions(offered: offered, penOn: penModel.penOn, draft: toDraft != nil, fingering: Self.offersFingering(notes: notes, guitar: onGuitar))
    }

    @ViewBuilder private func item(_ action: Action) -> some View {
        let label = word(action)
        switch action {
        case .focus:
            // Into focus: two arrows to the corners, unlike Insights' magnifier (#511 section 9).
            wordItem(icon(action), label) { run(action) }.accessibilityHint(text["focus.enterHint"])
        case .insights:
            wordItem(icon(action), label, on: insightsOpen) { run(action) }
        case .draft, .fingering:
            wordItem(icon(action), label) { run(action) }
        }
    }

    private func word(_ action: Action) -> String {
        switch action {
        case .focus: text["focus.enter"]
        case .draft: text["menu.draft"]
        case .fingering: text["fingering.menu"]
        case .insights: text["bar.insights"]
        }
    }

    /// Each action's kit icon: Focus's `expand`, Draft's `assemble`, the fingering's `fingering` (not «Руки»' `hands`,
    /// v1.11), Insights' `insight`.
    private func icon(_ action: Action) -> String {
        switch action {
        case .focus: "expand"
        case .draft: "assemble"
        case .fingering: "fingering"
        case .insights: "insight"
        }
    }

    private func run(_ action: Action) {
        switch action {
        case .focus: focusModel.enter()
        case .draft: toDraft?()
        // The fingers for the passage, both hands (v1.10): its card opens at the selection.
        case .fingering: score.suggestFingering()
        case .insights: insightsOpen.toggle()
        }
    }

    private func hasMore(_ actions: [Action]) -> Bool {
        actions.count > shown || offered.contains(.note) || offered.contains(.bookmark) || offered.contains(.more) || wholePhrase != nil
    }

    /// «Ещё…» with what has no room on the shelf and what the menu's More held, under the selection's name.
    private func more(_ dropped: [Action]) -> some View {
        Menu {
            Section(selectionName ?? text["menu.label"]) {
                ForEach(dropped, id: \.self) { action in
                    Button { run(action) } label: { Label(word(action), image: Icon.asset(icon(action))) }
                }
                // Note before Bookmark, as the kit's menu; a sheet of paper, not the kit's speech bubble, which read as the
                // assistant (Andrei, 2026-11-18). Each opens its card at the selection, as from the menu.
                if offered.contains(.note) {
                    Button {
                        contents.cancel()
                        marksModel.startNote()
                    } label: {
                        Label(text["menu.note"], image: "ic-memo")
                    }
                }
                if offered.contains(.bookmark) {
                    Button {
                        marksModel.noteDraft = nil
                        contents.start(title: score.bookmarkTitle)
                    } label: {
                        Label(text["menu.bookmark"], image: "ic-bookmark")
                    }
                }
                if let wholePhrase {
                    Button(wholePhrase) { score.selectWholePhrase() }
                }
            }
            if offered.contains(.more) {
                Section {
                    // The assistant opens at the selection (#582 item 17.2).
                    Button {
                        AssistantHereCard.open(assistant, score: score, settings: settings)
                    } label: {
                        Label(text["ask.menu"], image: "ic-insight")
                    }
                    // A new boundary at the selection's first note (the phrases spec, decision 5), where none starts.
                    if startsPhrase {
                        Button(text["phrases.start"]) { score.startPhrase() }
                    }
                    // What the page prints over the selected bars, for the notes' next reading (v1.6 c-14b3, E-scan-16).
                    if checkModel.check.takesMarks, let selection = selectionModel.selection {
                        WhatsWrongMenu(checkModel: checkModel, bars: selection.firstBar...max(selection.firstBar, selection.lastBar), text: text, told: true)
                    }
                }
            }
        } label: {
            HStack(spacing: CGFloat.ds("s-2")) {
                Icon(name: "more", size: CGFloat.ds("icon-s"))
                Text(text["menu.moreWord"]).lineLimit(1)
            }
        }
        .menuStyle(.button)
        .buttonStyle(DSItemStyle())
        .accessibilityLabel(text["menu.more"])
        // The walk finds it by this, apart from the bar's More and the shelf's «⋯».
        .accessibilityIdentifier("ml-selection-more")
        .help(text["menu.more"])
    }

    /// The selection by its bars, or by its phrase where it is one exactly: «Фраза 2 · такты 4–8» (the phrases spec,
    /// «Polish of option A» 5), the head of «Ещё…»; nil before the bars are known.
    private var selectionName: String? {
        guard let selection = selectionModel.selection, let bars = player.barBeats.bars(selection.onset..<selection.end, text) else { return nil }
        guard let unit = selectionModel.phrases?.unit(selected: selection) else { return bars }
        return text.format("selection.phrase", String(unit.number), bars)
    }

    /// «Вся фраза · такты 4–8» for a selection inside a phrase (the phrases spec, decision 5, from option C); nil otherwise.
    private var wholePhrase: String? {
        guard !viewOnly, let unit = selectionModel.phrases?.unit(enclosing: selectionModel.selection) else { return nil }
        guard let bars = player.barBeats.bars(unit.selectableOnset..<unit.selectableEnd, text) else { return text["phrases.whole"] }
        return text.format("phrases.wholeSpan", bars)
    }

    /// Whether «Ещё…» offers «Начать фразу здесь»: on the piece's working notes with the phrases' marks shown, where no
    /// phrase starts at the selection already.
    private var startsPhrase: Bool {
        guard !viewOnly, !marksModel.phraseMarksHidden, let selection = selectionModel.selection, let phrases = selectionModel.phrases else { return false }
        return !phrases.units.isEmpty && !phrases.units.contains { $0.onset == selection.onset }
    }
}

/// Clear selection (#338): the one way to let go of a selection, as a tap elsewhere on the page or the roll keeps it. At
/// a fingertip's square, as the shelf's other icons (#495 UX-11).
struct ClearSelectionButton: View {
    @ObservedObject var score: ScoreController
    let text: UIText

    var body: some View {
        Button {
            score.clearSelection()
        } label: {
            Icon(name: StylusRules.RingControl.clearSelection.icon)
        }
        .buttonStyle(DSIconItemStyle())
        // Escape removes the selection too (the modes, version 0.5).
        .keyboardShortcut(.escape, modifiers: [])
        .accessibilityLabel(text["menu.clearSelection"])
        .help(text["menu.clearSelection"])
    }
}
