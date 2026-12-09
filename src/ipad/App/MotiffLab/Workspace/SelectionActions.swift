import SwiftUI

/// The doors on the bottom shelf (v1.15 «Путь фразы», plan item 1; the selection's actions since v1.11, the lead's
/// decision 6): with a selection, the same on two bars or sixteen, «Сам» (v1.18), «Как сыграть», «Понять», «Своё» and «Дальше», each its
/// icon and its word; with none, the piece's, «Карта пьесы» and «С фразы N» (plan item 3), or, once the piece remembers a
/// place worked at, «Продолжить · середина A» in its place (v1.16, `DoorPath.memory`). «Сам» closes the selection's
/// notes (`ClosedNotes`) and opens Insights on its lens (`TryFirst.lens`), «Как сыграть» on its own (`HowToPlay.lens`),
/// «Понять» on every lens; «Своё» is a short menu, «Попробовать», «Другая тональность» and
/// «Черновик»; «Дальше» moves the selection on by its own length (`SelectionNext`). Playing is the shelf's Play and Цикл,
/// no door. «Ещё…» keeps Заметка, Закладка, «Вся фраза», Спросить, «Начать фразу здесь» and «Что не так?» and holds
/// Фокус, Аппликатура and Черновик, the shelf's actions of 1.11, so each stays reachable; then Clear selection. The cards
/// they open open at the selection as before (`SelectionCard`). Where the shelf has no room, the doors go into «Ещё…» from
/// the last (`shown`, E-shelf-2), the piece's into the shelf's «⋯» first (`droppedPieceDoors`, E-doors-13). It holds
/// only what applies and what works where it is (`offered`). One door at most is filled: the next to open once the
/// selection was heard whole (`DoorPath`), or «Карта пьесы» on a piece never worked on.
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
    /// The lens «Как сыграть» and «Понять» open Insights on, which lights the door of the one open.
    @ObservedObject var insights: InsightsController
    /// The door to open next, filled once the selection was heard whole (`DoorPath`); told each door opened; the place
    /// passed last, which «Продолжить» selects.
    @ObservedObject var path: DoorPath
    /// Whether the piece had no work in it as it opened (`PieceIntro`): «Карта пьесы» is filled then.
    @ObservedObject var intro: PieceIntro
    let text: UIText
    @Binding var insightsOpen: Bool
    /// «Черновик» (v1.1, ADR 0034): the «В черновик» sheet for the passage; nil where the notes shown are a draft's.
    let toDraft: (() -> Void)?
    /// On a view only to be shown (Notes or a draft over the piece, v1.1): only what works there (`offered`).
    let viewOnly: Bool
    /// The guitar version on the page (v1.9 и-1): no Note there (`offered`) and no piano fingering.
    let onGuitar: Bool
    /// «Другая тональность» in «Своё»: the shelf's key (v1.13), its popover opened at the doors; nil where the key is not
    /// offered (a draft's view, notes shown over the piece, «Фокус»).
    let key: KeyButton?
    /// The map is being worked out by music-core (E-dna-1): its door shows it is busy.
    let mapOpening: Bool
    /// «Карта пьесы», the piece's door (`ScoreScreenContent.openDna`, the one way the map opens).
    let openMap: () -> Void
    /// How many of `actions` stand on the shelf; the rest are in «Ещё…» (the shelf's `Pill` chooses by its room, E-doors-7).
    var shown = Int.max
    @EnvironmentObject private var settings: DeviceSettings
    @EnvironmentObject private var assistant: AssistantController
    /// «Другая тональность» chosen in «Своё»: the key's popover, at the doors.
    @State private var keyAsked = false

    /// The doors, in their order on the shelf; a selection's five, or the piece's two.
    enum Action: Hashable { case tryFirst, howToPlay, understand, own, next, map, fromPhrase, goOn }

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

    /// A selection's doors, in their order: «Сам», but not on a guitar version (plan default 8), «Как сыграть» and «Понять»
    /// where Insights reads the passage (over notes, not on a view only shown, E-self-1); «Своё» where one of its three works
    /// there (Insights' tries, the key, a draft); «Дальше» always (E-doors-1).
    static func doors(offered: [Item], key: Bool, draft: Bool, guitar: Bool) -> [Action] {
        let reads = offered.contains(.insights)
        var doors: [Action] = reads && !guitar ? [.tryFirst] : []
        if reads { doors += [.howToPlay, .understand] }
        if reads || key || draft { doors.append(.own) }
        return doors + [.next]
    }

    /// The piece's doors with nothing selected (plan item 3): «Карта пьесы», and «С фразы N» where the piece has phrases;
    /// «Продолжить · …» in its place where the piece remembers a place worked at (`goOn`, v1.16).
    static func pieceDoors(phrases: Bool, goOn: Bool = false) -> [Action] {
        if goOn { return [.map, .goOn] }
        return phrases ? [.map, .fromPhrase] : [.map]
    }

    /// How many doors there are: the shelf tries each count down from it.
    var count: Int { actions.count }

    /// The same doors, `count` of them on the shelf.
    func showing(_ count: Int) -> SelectionActions {
        var actions = self
        actions.shown = count
        return actions
    }

    var body: some View {
        let actions = self.actions
        HStack(spacing: CGFloat.ds("s-1")) {
            ForEach(actions.prefix(shown), id: \.self) { door($0) }
            if hasMore(actions) {
                more(Array(actions.dropFirst(shown)))
            }
            if selected { ClearSelectionButton(score: score, text: text) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(selected ? text["menu.label"] : text["doors.piece"])
        // E-doors-6: «Другая тональность» opens the shelf's «Тональность» here, at the doors, wherever the key stands.
        .background {
            if let key { Color.clear.keyPopover(isPresented: $keyAsked, key: key) }
        }
    }

    private var selected: Bool { selectionModel.selection != nil }

    private var notes: Bool { !(selectionModel.selection?.noteIds.isEmpty ?? true) }

    private var offered: [Item] { Self.offered(viewOnly: viewOnly, notes: notes, guitar: onGuitar) }

    private var fingering: Bool { Self.offersFingering(notes: notes, guitar: onGuitar) }

    private var actions: [Action] {
        guard selected else { return Self.pieceDoors(phrases: startUnit != nil, goOn: path.memory?.latestPlace != nil) }
        return Self.doors(offered: offered, key: key != nil, draft: toDraft != nil, guitar: onGuitar)
    }

    /// The phrase «С фразы N» selects (`SelectionNext.startPhrase`, E-doors-8).
    private var startUnit: PhraseUnit? {
        SelectionNext.startPhrase(selectionModel.phrases, at: player.tick)
    }

    /// A door on the shelf: «Своё» and «Дальше» open their menus, the rest act at once.
    @ViewBuilder private func door(_ action: Action) -> some View {
        switch action {
        case .own, .next:
            Menu {
                items(action)
            } label: {
                HStack(spacing: CGFloat.ds("s-2")) {
                    Icon(name: icon(action), size: CGFloat.ds("icon-s"))
                    Text(word(action)).lineLimit(1)
                }
            }
            .menuStyle(.button)
            .buttonStyle(DSItemStyle(filled: action == emphasised))
            .accessibilityHint(hint(action))
            .accessibilityIdentifier("ml-door-\(action)")
            .accessibilityShowsLargeContentViewer()
        default:
            wordItem(icon(action), word(action), on: lit(action), filled: action == emphasised) { run(action) }
                .disabled(action == .map && mapOpening)
                .accessibilityLabel(spoken(action))
                .accessibilityHint(hint(action))
                .accessibilityIdentifier("ml-door-\(action)")
        }
    }

    /// The items of «Своё»'s or «Дальше»'s menu, under the selection's name.
    @ViewBuilder private func items(_ action: Action) -> some View {
        if action == .own {
            Section(pathName) {
                // The tries live on the facts, so «Попробовать» is Insights on every lens (the brief's lane «doors» 1).
                if offered.contains(.insights) {
                    Button { own { show(lens: nil) } } label: { Label(text["doors.try"], image: "ic-insight") }
                }
                if key != nil {
                    Button { own { keyAsked = true } } label: { Label(text["doors.otherKey"], image: "ic-keysig") }
                }
                if let toDraft {
                    Button { own(toDraft) } label: { Label(text["menu.draft"], image: "ic-assemble") }
                }
            }
        } else if let selection = selectionModel.selection {
            let next = SelectionNext.items(selection: selection, lastBar: player.barBeats.lastBar, phrases: selectionModel.phrases, text: text)
            Section(pathName) {
                ForEach(next.items, id: \.words) { item in
                    Button(item.words) {
                        guard let target = item.target else { return }
                        path.open(.next)
                        go(target)
                    }
                        .disabled(item.target == nil)
                }
                // E-doors-4: at the piece's end the items stay, dimmed, and say why.
                if let why = next.why { Text(why) }
            }
        }
    }

    private func word(_ action: Action) -> String {
        switch action {
        case .tryFirst: text["doors.tryFirst"]
        case .howToPlay: text["doors.howToPlay"]
        case .understand: text["doors.understand"]
        case .own: text["doors.own"]
        case .next: text["doors.next"]
        case .map: text["dna.title"]
        case .fromPhrase: text.format("doors.fromPhrase", String(startUnit?.number ?? 1))
        // The place as music-core names it, by its role in the form (decision record 0040), never made up here.
        case .goOn: text.format("doors.goOn", path.memory?.latestPlace?.short ?? "")
        }
    }

    /// A door's name for VoiceOver: its word, but «Продолжить · середина раздела A» with the place's full name as
    /// music-core says it after other words, where the shelf shows the short one (the lead, 2026-12-08, E-path-7).
    private func spoken(_ action: Action) -> String {
        guard action == .goOn, let place = path.memory?.latestPlace else { return word(action) }
        return text.format("doors.goOn", place.nameInLine)
    }

    /// What a door opens, for VoiceOver.
    private func hint(_ action: Action) -> String {
        switch action {
        case .tryFirst: text["doors.tryFirstHint"]
        case .howToPlay: text["doors.howToPlayHint"]
        case .understand: text["doors.understandHint"]
        case .own: text["doors.ownHint"]
        case .next: text["doors.nextHint"]
        case .map: text["doors.mapHint"]
        case .fromPhrase: text["doors.fromPhraseHint"]
        case .goOn: text["doors.goOnHint"]
        }
    }

    /// Each door's kit icon: «Сам» the closed eye, «Как сыграть» practice's, «Понять» Insights' (the bar's Insights opens the same stream),
    /// «Своё» the draft's `assemble`, «Дальше» the step's `fwd`, the map Piece DNA's, «С фразы» and «Продолжить» the phrases'.
    private func icon(_ action: Action) -> String {
        switch action {
        case .tryFirst: "eyeoff"
        case .howToPlay: "practice"
        case .understand: "insight"
        case .own: "assemble"
        case .next: "fwd"
        case .map: "dna"
        case .fromPhrase, .goOn: "phrases"
        }
    }

    /// A door run: told to the path (`DoorPath.open`), then done; «Сам» is told only by «Открыть ноты» (plan default 4).
    /// A lit door pressed again closes Insights, as the bar's Insights does (E-doors-2): nothing opens, so the path is not
    /// told and no step is kept (E-path-5). Changes the panels, and with «Сам» the closed notes.
    private func run(_ action: Action) {
        if lit(action) {
            insightsOpen = false
            return
        }
        if action != .tryFirst { path.open(action) }
        switch action {
        case .tryFirst:
            closeNotes()
            show(lens: TryFirst.lens)
        case .howToPlay: show(lens: HowToPlay.lens)
        case .understand: show(lens: nil)
        case .map: openMap()
        case .fromPhrase: if let unit = startUnit { go(.span(unit.selectableOnset..<unit.selectableEnd)) }
        // The place passed last, where its doors are as they were left (`DoorPath.start`).
        case .goOn: if let place = path.memory?.latestPlace { go(.span(place.span)) }
        // Menus: their items act (`items`).
        case .own, .next: break
        }
    }

    /// Insights open on `lens` («Как сыграть»), or on every lens (`nil`, «Понять», «Попробовать»): the lens set, never
    /// toggled off (`InsightsController.show(lens:)`, `filter(nil)`). Changes the Insights' lens and the panels.
    private func show(lens: String?) {
        if let lens { insights.show(lens: lens) } else { insights.filter(nil) }
        insightsOpen = true
    }

    /// «Сам» closes the selection's notes, both hands, unless they are closed already (its lens was only put away,
    /// E-self-2): what was opened there stays. Changes the closed notes.
    private func closeNotes() {
        guard let selection = selectionModel.selection, score.closedNotes.span != selection.onset..<selection.end else { return }
        score.closedNotes.close(selection, hands: .both)
    }

    /// «Сам» and «Как сыграть» are lit while Insights shows their lens, «Понять» while it shows any other.
    private func lit(_ action: Action) -> Bool {
        switch action {
        case .tryFirst: insightsOpen && insights.lens == TryFirst.lens
        case .howToPlay: insightsOpen && insights.lens == HowToPlay.lens
        case .understand: insightsOpen && insights.lens != HowToPlay.lens && insights.lens != TryFirst.lens
        default: false
        }
    }

    /// An item of «Своё» chosen: the door opened (`DoorPath.open`), then the item done.
    private func own(_ item: () -> Void) {
        path.open(.own)
        item()
    }

    private var emphasised: Action? {
        Self.emphasised(actions, shown: shown, path: selected ? (path.heard, path.opened) : nil, tried: path.tried, fillsMap: intro.fillsMap)
    }

    /// The door filled (E-doors-11, E-doors-12), only one of the `shown` on the shelf, never one moved into «Ещё…»
    /// (E-shelf-2): with a selection (its `path`), the first not opened once it was heard whole (`DoorPath.emphasised`),
    /// «Сам» only where the piece was `tried` (`DoorPath.tried`; false, as before 1.18); with none, «Карта пьесы» while
    /// `fillsMap` (`PieceIntro.fillsMap`).
    static func emphasised(_ actions: [Action], shown: Int, path: (heard: Bool, opened: Set<Action>)?, tried: Bool = false, fillsMap: Bool) -> Action? {
        let onShelf = Array(actions.prefix(shown))
        guard let path else { return fillsMap && onShelf.contains(.map) ? .map : nil }
        return DoorPath.emphasised(onShelf, heard: path.heard, opened: path.opened, tried: tried)
    }

    /// The selection moved on by «Дальше» or made by «С фразы N» (`ScoreController.select(_:)`). Changes the selection.
    private func go(_ target: SelectionNext.Target) {
        Task { await score.select(target) }
    }

    /// Whether «Ещё…» stands: a selection's, with the doors that have no room or its own items. With nothing selected
    /// never: the piece's doors with no room are rows of the shelf's «⋯» (`droppedPieceDoors`, E-doors-13).
    private func hasMore(_ actions: [Action]) -> Bool {
        guard selected else { return false }
        guard actions.count <= shown else { return true }
        return !penModel.penOn || fingering || toDraft != nil || !offered.isEmpty || wholePhrase != nil
    }

    /// The piece's doors that have no room on the shelf (nothing selected), as rows of the shelf's «⋯» (`Pill`,
    /// E-doors-13): they give way before the tempo, the key and the roll; the map is a tap away under the title too.
    @ViewBuilder var droppedPieceDoors: some View {
        if !selected {
            ForEach(Array(actions.dropFirst(shown)), id: \.self) { action in
                Button { run(action) } label: { Label(word(action), image: Icon.asset(icon(action))) }
            }
        }
    }

    /// «Ещё…» with the doors that have no room on the shelf, Фокус, Аппликатура and Черновик (the shelf's until 1.15), and
    /// what the menu's More held, under the selection's name.
    private func more(_ dropped: [Action]) -> some View {
        Menu {
            Section(pathName) {
                ForEach(dropped, id: \.self) { action in
                    switch action {
                    case .own, .next:
                        Menu { items(action) } label: { Label(word(action), image: Icon.asset(icon(action))) }
                    default:
                        Button { run(action) } label: { Label(word(action), image: Icon.asset(icon(action))) }
                            .accessibilityLabel(spoken(action))
                    }
                }
                if selected { selectionItems }
            }
            if offered.contains(.more), selected {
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

    /// The selection's own items of «Ещё…»: Фокус (not while the Pen writes, as the menu had it), Аппликатура and Черновик,
    /// the shelf's actions of 1.11 (the walk's `selectionAction` finds them here), then Заметка, Закладка and «Вся фраза».
    @ViewBuilder private var selectionItems: some View {
        if !penModel.penOn {
            // Into focus: two arrows to the corners, unlike Insights' magnifier (#511 section 9).
            Button { focusModel.enter() } label: { Label(text["focus.enter"], image: "ic-expand") }
        }
        if fingering {
            // The fingers for the passage, both hands (v1.10): its card opens at the selection.
            Button { score.suggestFingering() } label: { Label(text["fingering.menu"], image: "ic-fingering") }
        }
        if let toDraft {
            Button(action: toDraft) { Label(text["menu.draft"], image: "ic-assemble") }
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

    /// The path's label (plan item 1): what is selected, by its bars, or by its phrase where it is one exactly, «Фраза 3 ·
    /// такты 9–16» (`selectionName`); «Пьеса» with nothing selected.
    private var pathName: String {
        selectionName ?? text[selected ? "menu.label" : "doors.piece"]
    }

    /// The selection by its bars, or by its phrase where it is one exactly: «Фраза 2 · такты 4–8» (the phrases spec,
    /// «Polish of option A» 5), the head of «Ещё…» and the doors' menus; nil before the bars are known.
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
