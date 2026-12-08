import SwiftUI

/// The pill, since v1.7 e-1 the bottom shelf of «Пюпитр» (spec score-reading §3.2): at the left end Undo and Redo
/// (`ShelfHistory`, v1.11, the lead's decision 4), then Play with the place in words («такт 7, доля 2»), the chip back
/// to the playing while the page is scrolled away from it, with a selection Цикл with its bars and the phrase's ‹ ›; in
/// the middle the tempo, the hands and the metronome; at the right the piano roll and the assistant, where the hand
/// looks for them (Andrei's 0.8 test, findings 7 and 8). Beside the tempo the key, «Тональность: ля минор»
/// (`KeyButton`, v1.13 plan item 1), on the piece's own notes out of «Фокус». The middle holds the hands and the doors,
/// each its icon and its word (`SelectionActions`: the selection's actions since v1.11, the lead's decision 6; the
/// doors since v1.15, a selection's or with none the piece's), beside the tempo and the metronome where the shelf has
/// room for all. Its other controls show their icons alone, their words for VoiceOver and the pointer's tip (v0.10,
/// finding 22); what shows a value keeps it: the place, Цикл's bars, the tempo, the key and the hands, which say the
/// mode. Where it has no room, the piece's doors (nothing selected) go first, one by one into «⋯» (E-doors-13), then
/// the key says its name alone, then goes into «⋯» (E-key-18), then the tempo, the metronome and the roll go there too
/// (Andrei's answer A), then the phrase's steps, then a selection's doors one by one into its «Ещё…» (E-shelf-2), and
/// last the place shows its bar alone and Цикл its icon alone (E-shelf-6); Undo, Redo and the chip back to the playing
/// stay beside Play. Every control takes a fingertip (`h-touch`, the shelf's `itemReach`). It
/// shows what it is handed and calls the actions it is handed; the shelf it lies on is the screen's
/// (`ScoreScreenContent.bottomShelf`).
struct Pill: View {
    @ObservedObject var player: Player
    @ObservedObject var selectionModel: SelectionModel
    @ObservedObject var focusModel: FocusModel
    /// A draft's приёмы (v1.1): while their pill steps through them, the phrase's steps are not offered here.
    @ObservedObject var draftModel: DraftTechniquesModel
    @ObservedObject private var metronome = Metronome.shared
    let text: UIText
    /// Expand's passage while it is open, which Play plays round and round (`ScoreController.expandPassage`); nil out of it.
    let passage: Range<Double>?
    /// The phrase before (-1) or after (1), from the pill's ‹ › (`ScoreController.step`).
    let step: (Int) -> Void
    /// The piece tempo the player typed, kept with the piece (`ScoreController.setPieceTempo`).
    let setPieceTempo: (Int?) -> Void
    /// The bar the music plays in while the page is scrolled away from it (testing item 4); nil while there is none.
    let backTo: Int?
    /// The chip's action: the page back to the playing (`ScoreController.returnToPlayhead`).
    let back: () -> Void
    /// The roll's drawer, which its button opens and puts away.
    @Binding var rollOpen: Bool
    /// Whether the drawer holds «Гриф»: the guitar version shows (`GuitarViewModel.shown`, v1.9 и-2).
    let fretboard: Bool
    /// Whether the assistant's panel is open: its button is lit.
    let assistantOpen: Bool
    /// Undo and Redo of the tool in force, at the left end.
    let history: ShelfHistory
    /// The doors where they stand (out of focus, the roll's drawer closed, as the menu over the selection was): a
    /// selection's, or with none the piece's; nil otherwise.
    let doors: SelectionActions?
    /// «Тональность» (v1.13) where the key is offered (the piece's own notes, out of «Фокус»); nil otherwise.
    let key: KeyButton?
    /// The assistant's button: its panel with the conversation it had, or closed (ScoreWorkspace.assistantPressed).
    let assistantPressed: () -> Void

    /// The tempo's popover opened from «⋯» while the pill has no room for the tempo (finding 22).
    @State private var tempoFromMore = false
    /// The key's popover opened from «⋯» while the pill has no room for the key (E-key-18).
    @State private var keyFromMore = false

    /// How much of the pill has room on it (finding 22): all of it; all but the tempo, the metronome and the roll, which go
    /// into «⋯»; and with less still, the phrase's steps go there too. The chip back to the playing stays in each (E-score-7).
    enum Room { case full, compact, tight }

    /// How the key stands in a full room (E-key-18): its words, its name alone, or in «⋯». Out of a full room it is in «⋯»
    /// with the tempo.
    enum KeyRoom { case words, name, more }

    /// One way to lay the shelf out: its room, how many of the doors stand on it (nil: no doors), whether
    /// the place and Цикл are short (`PositionTransport.short`), and how the key stands.
    struct Fit: Hashable {
        var room: Room
        var actions: Int?
        var short = false
        var key = KeyRoom.words
    }

    /// The layouts tried, roomiest first. Without doors: full, compact, tight. With them, the same rooms with every door
    /// beside them (a wide landscape shelf keeps the tempo, the metronome and the roll), then tight with one door fewer at
    /// a time, down to «Ещё…» alone (E-shelf-2). Last, that with the place and Цикл short (E-shelf-6). With the key,
    /// the full room is tried with its words, its name alone and with it in «⋯», before the tempo gives way (E-key-18).
    /// The piece's doors (`piece`, nothing selected) give way first instead, one at a time into «⋯», before the key,
    /// the tempo, the metronome and the roll, which are used at the instrument every minute (E-doors-13); then as
    /// without doors.
    static func fits(actions count: Int?, key: Bool = false, piece: Bool = false) -> [Fit] {
        if piece, let count {
            let fewer = stride(from: count, through: 0, by: -1).map { Fit(room: .full, actions: $0) }
            let rest = fits(actions: nil, key: key).dropFirst()
            return fewer + rest.map { Fit(room: $0.room, actions: 0, short: $0.short, key: $0.key) }
        }
        let full = (key ? [KeyRoom.words, .name, .more] : [.words]).map { Fit(room: .full, actions: count, key: $0) }
        let rooms = full + [Room.compact, .tight].map { Fit(room: $0, actions: count) }
        guard let count else { return rooms + [Fit(room: .tight, short: true)] }
        let fewer = stride(from: count - 1, through: 0, by: -1).map { Fit(room: .tight, actions: $0) }
        return rooms + fewer + [Fit(room: .tight, actions: 0, short: true)]
    }

    /// Whether the doors on the shelf are the piece's (nothing selected): they give way into «⋯» (E-doors-13).
    private var pieceDoors: Bool { selectionModel.selection == nil }

    /// The doors on the shelf in `fit`; nil for none, as for the piece's doors all in «⋯» (E-doors-13).
    private func doorsShown(_ fit: Fit) -> SelectionActions? {
        guard let shown = fit.actions, !(pieceDoors && shown == 0) else { return nil }
        return doors?.showing(shown)
    }

    /// The piece's doors with no room in `fit`, which «⋯» holds (E-doors-13); nil where none is left out.
    private func droppedPieceDoors(_ fit: Fit) -> SelectionActions? {
        guard pieceDoors, let doors, let shown = fit.actions, shown < doors.count else { return nil }
        return doors.showing(shown)
    }

    /// Whether the key stands on the shelf in `fit` rather than in «⋯».
    private func keyOnShelf(_ fit: Fit) -> Bool {
        fit.room == .full && fit.key != .more
    }

    var body: some View {
        // As built while it fits; with no room (a narrow Split View, portrait with a selection, a large text size), the
        // tempo, the metronome and the roll go into «⋯» and play, the place, Цикл and the hands stay (finding 22, Andrei's
        // answer A of 2026-11-19 09:55 UTC), then the phrase's steps too, then the doors, and last the place
        // and Цикл go short; Undo, Redo and the chip back to the playing never go (E-score-7, E-shelf-1, E-shelf-6).
        // SwiftUI measures: the first that fits the width the shelf gives, else the last.
        ViewThatFits(in: .horizontal) {
            ForEach(Self.fits(actions: doors?.count, key: key != nil, piece: pieceDoors), id: \.self) { items($0) }
        }
        // A bar's type stops growing at the largest of the standard sizes, as the iPad's own bars do; at the accessibility
        // sizes the place and Цикл show large on a long press (Apple HIG, the large content viewer; E-shelf-6).
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .frame(height: CGFloat.ds("h-touch"))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["transport.label"])
    }

    /// The three groups across the shelf: the left and the right at the shelf's ends, the middle centred between them
    /// (where one end is wider than its half, the middle gives way to it and never covers it).
    private func items(_ fit: Fit) -> some View {
        HStack(spacing: CGFloat.ds("s-4")) {
            start(fit).fixedSize().frame(maxWidth: .infinity, alignment: .leading)
            middle(fit, actions: doorsShown(fit)).fixedSize()
            end(fit).fixedSize().frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    /// Undo and Redo, Play with the place and Цикл, which wait for the player, the chip back to the playing in every room
    /// (the one target that matters while playing, E-score-7), and the phrase's steps while there is room for them.
    private func start(_ fit: Fit) -> some View {
        HStack(spacing: CGFloat.ds("s-1")) {
            history
            ItemDivider()
            // The playback model (v0.5.2, #495 UX-10): one Play, cobalt or ink by the place, and Цикл with the span; in
            // Expand the same Play over its passage, which always loops (v0.6.4, spec 8).
            PositionTransport(player: player, passage: passage, text: text, short: fit.short)
                .disabled(!player.ready)
            backChip
            if fit.room != .tight {
                stepButtons.disabled(!player.ready)
            }
        }
    }

    /// Scrolled away from the playing, the way back to it beside Play (testing item 4; in the shelf since v1.7 e-1,
    /// E-score-7): it comes and goes with the scroll, never over the page.
    @ViewBuilder private var backChip: some View {
        if let backTo {
            Button(action: back) {
                HStack(spacing: CGFloat.ds("s-1")) {
                    Icon(name: "play", size: CGFloat.ds("icon-s"))
                    Text(text.format("transport.backToPlay", barsText(backTo, backTo, text))).dsType(.label).lineLimit(1)
                }
                .foregroundStyle(Color.ds("accent"))
            }
            .buttonStyle(DSItemStyle())
            .transition(.opacity)
        }
    }

    /// The tempo, the key, the hands and the metronome; without room the hands alone, the rest in «⋯»; the key and the
    /// doors after them do not wait for the player.
    private func middle(_ fit: Fit, actions: SelectionActions?) -> some View {
        HStack(spacing: CGFloat.ds("s-1")) {
            if fit.room == .full {
                // The tempo observes only itself (#511 section 17), so it opens and changes while playing.
                TempoControl(tempo: player.tempo, text: text, setPiece: setPieceTempo)
                    .equatable()
                    .disabled(!player.ready)
            }
            if let key, keyOnShelf(fit) { key.shortened(fit.key == .name) }
            HStack(spacing: CGFloat.ds("s-1")) {
                handsControls
                if fit.room == .full {
                    ItemDivider()
                    // The metronome clicks at once, with or without Play; held, a slide sets its tempo (#521 section 15). Its
                    // icon alone, as the roll's and the assistant's (finding 22).
                    iconItem("metronome", text["transport.metronome"], on: metronome.running) { metronome.toggle() }
                        .modifier(MetronomeHold(metronome: metronome, text: text) { metronome.toggle() })
                }
            }
            .disabled(!player.ready)
            if let actions {
                ItemDivider()
                actions
            }
        }
    }

    /// The roll and the assistant, with «⋯» before them where the shelf has no room (in a full room, for the key alone).
    private func end(_ fit: Fit) -> some View {
        HStack(spacing: CGFloat.ds("s-1")) {
            if fit.room == .full {
                // The roll in its drawer (finding 7), «Гриф» on a guitar version (v1.9 и-2); in Expand the bar's Notes | Piano
                // roll shows the passage as a roll.
                if !focusModel.focused {
                    iconItem(drawer.icon, text[drawer.label], on: rollOpen) { rollOpen.toggle() }
                }
            }
            if fit.room != .full || (key != nil && !keyOnShelf(fit)) || droppedPieceDoors(fit) != nil {
                more(fit)
            }
            // The assistant (finding 8, Andrei's card of 2026-11-18 21:49 UTC): its panel with the last conversation, or
            // closed; an Ask elsewhere opens it empty.
            iconItem("note", text["pill.assistant"], on: assistantOpen, action: assistantPressed)
                .accessibilityHint(text["pill.assistantHint"])
        }
    }

    /// «⋯» with what the shelf had no room for, by their words, in the shelf's order: in a tight room, the phrase before
    /// and after; the piece's doors without room (E-doors-13); out of a full room the tempo, whose item opens its
    /// popover here; the key, whose item opens its popover here too; out of a full room the metronome on or off and the
    /// roll's drawer, not in Expand. The tempo and the metronome wait for the player.
    private func more(_ fit: Fit) -> some View {
        let all = fit.room != .full
        return Menu {
            if fit.room == .tight && stepsShown {
                Button {
                    step(-1)
                } label: {
                    Label(text["focus.previous"], image: "ic-back")
                }
                .disabled(!player.ready || !focusModel.canStepBack)
                Button {
                    step(1)
                } label: {
                    Label(text["focus.next"], image: "ic-fwd")
                }
                .disabled(!player.ready || !focusModel.canStepOn)
            }
            if let dropped = droppedPieceDoors(fit) { dropped.droppedPieceDoors }
            if all {
                TempoMenuItem(tempo: player.tempo, text: text) { tempoFromMore = true }
                    .disabled(!player.ready)
            }
            if let key, !keyOnShelf(fit) {
                KeyMenuItem(model: key.model, text: text) { keyFromMore = true }
            }
            if all {
                Toggle(isOn: Binding(get: { metronome.running }, set: { _ in metronome.toggle() })) {
                    Label(text["transport.metronome"], image: "ic-metronome")
                }
                .disabled(!player.ready)
                if !focusModel.focused {
                    Toggle(isOn: $rollOpen) {
                        Label(text[drawer.label], image: Icon.asset(drawer.icon))
                    }
                }
            }
        } label: {
            Icon(name: "more")
        }
        .menuStyle(.button)
        .buttonStyle(DSIconItemStyle(on: tempoFromMore || keyFromMore))
        .accessibilityLabel(text["bar.more"])
        // «Ещё» as the bar's More is: the walk tells them apart by this.
        .accessibilityIdentifier("ml-pill-more")
        .help(text["bar.more"])
        .tempoPopover(isPresented: $tempoFromMore, tempo: player.tempo, text: text, setPiece: setPieceTempo)
        // The key's popover from its own anchor of the same frame: one popover to a view.
        .background {
            if let key { Color.clear.keyPopover(isPresented: $keyFromMore, key: key) }
        }
        // With room again «⋯» goes, and its popovers with it, not to come back when the room goes again.
        .onDisappear {
            tempoFromMore = false
            keyFromMore = false
        }
    }

    /// Hands separately at the instrument (#328): both, right or left, two touches away. The hands are the ones music-core
    /// gives the notes, and the menu says when they were worked out rather than read from the file. On a guitar version
    /// (v1.9 и-1) its voices instead, where it has two («Мелодия и бас»).
    @ViewBuilder private var handsControls: some View {
        if let guitar = player.guitar {
            if guitar.level == .melodyAndBass { voicesControls }
        } else if player.handsHeld.canSeparate {
            let label = text.format("pill.handsLabel", text[player.hands.labelKey])
            Menu {
                Picker(label, selection: $player.hands) {
                    ForEach(PlayerHands.allCases, id: \.self) { Text(text[$0.labelKey]).tag($0) }
                }
                if player.handsHeld.inferred {
                    Text(text["import.handsInferredWhy"])
                }
            } label: {
                HStack(spacing: 6) {
                    Icon(name: "hands")
                    Text(text[player.hands.labelKey])
                }
            }
            .menuStyle(.button)
            .buttonStyle(DSItemStyle(on: player.hands != .both))
            .accessibilityLabel(label)
            .accessibilityHint(player.handsHeld.inferred ? text["import.handsInferredWhy"] : "")
        }
    }

    /// «Голоса» (UX «Гитара в приложении» 1а): the guitar version's melody and bass, or one alone, as the hands are chosen.
    private var voicesControls: some View {
        let label = text.format("pill.voicesLabel", text[player.voices.labelKey])
        return Menu {
            Picker(label, selection: $player.voices) {
                ForEach(GuitarVoices.allCases, id: \.self) { Text(text[$0.labelKey]).tag($0) }
            }
        } label: {
            HStack(spacing: CGFloat.ds("s-1")) {
                Icon(name: "layers")
                Text(label)
            }
        }
        .menuStyle(.button)
        .buttonStyle(DSItemStyle(on: player.voices != .all))
        .accessibilityLabel(label)
    }

    /// What the drawer button opens, its icon and its words: the piano roll, or «Гриф» while a guitar version shows (UX
    /// «Гитара в приложении» 1а, «Кнопка ролла открывает «Гриф»»).
    private var drawer: (icon: String, label: String) {
        fretboard ? ("fretboard", "bar.fretboard") : ("roll", "bar.roll")
    }

    /// The phrase before or after without lifting it into focus (#328), with a selection out of Expand; not while a draft's
    /// приёмы are stepped through (`DraftTechniquesModel.stepping`), so one pair of ‹ › is on the screen.
    private var stepsShown: Bool {
        selectionModel.selection != nil && !focusModel.focused && !draftModel.stepping
    }

    @ViewBuilder private var stepButtons: some View {
        if stepsShown {
            stepItem("back", text["focus.previous"], enabled: focusModel.canStepBack) { step(-1) }
            stepItem("fwd", text["focus.next"], enabled: focusModel.canStepOn) { step(1) }
        }
    }
}
