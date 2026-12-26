import Foundation

/// What Expand needs of the score it lifts a passage from (ADR 0031 section 3, v1.6 i-10b), as `PenScore`, `CheckScore`
/// and `SourcesScore`: the page and the piece, whether the pages are drawn and the Pen is on, the version shown on the
/// score (Sources', handed in as values), the page held still under the veil, a passage selected, a tick brought into
/// view, and the problem line. ScoreController, the composition root, is it.
@MainActor
protocol FocusScore: AnyObject {
    /// The score's page, the one way to its functions (`PageCommand`).
    var scorePage: ScorePage { get }
    /// The piece open in music-core; nil while none is.
    var pieceId: Int32? { get }
    /// Whether the pages are drawn, so the card can open on them.
    var shown: Bool { get }
    /// The other version shown on the score (`VersionShelf.shown`); nil for none.
    var versionShown: VersionEntry? { get }
    /// The id of the version shown on the score (`VersionShelf.shownId`); nil for none.
    var versionShownId: String? { get }
    /// The bars the version shown has otherwise and that are still to look at (`VersionShelf.differing`).
    var versionDiffering: [Int] { get }
    /// The page under the veil held still, or let go: it does not scroll while still.
    func holdPage(still: Bool)
    /// A passage selected through music-core, as a tap selects it.
    func selectPassage(from start: Double, to end: Double) async
    /// The page scrolled smoothly to where a tick is.
    func reveal(_ tick: Double) async
    /// How many semitones from the written notes the pages show them (the key shown, v1.10): the card and a version heard
    /// in focus move as far.
    var semitonesShown: Int { get }
}

/// Where the selection in focus is, which the card's words say (`FocusCardWords`): its bars, and the phrase it is exactly
/// with its number among the piece's phrases; no phrase for a passage that is not one.
struct FocusPlace: Equatable {
    struct Phrase: Equatable {
        var name: String
        var number: Int
        var count: Int
    }

    var passage: ScoreSelection
    var phrase: Phrase?
}

/// The words the card on the page shows, which the interface gives: FocusModel says none itself (v2.0 stage 0).
protocol FocusCardWords {
    /// The card's label, where the selection is; nil without one.
    func cardLabel(_ place: FocusPlace?) -> String
    /// The way back's name, by where Expand was opened from (#521 17).
    func back(to entry: ExpandEntry) -> String
    /// The ossia's label above the phrase: the variation being tried, by its name.
    func ossiaLabel(variation name: String) -> String
    /// The ossia's label above the phrase: another version of the piece, by its name (0022, section 5).
    func ossiaLabel(version name: String) -> String
}

/// Expand and what plays for the selection (ADR 0031 section 3, S3): where Expand was opened from (#521 17), whether the
/// card shows the phrase as a roll (testing item 12), the variation tried as
/// the card's ossia, the version shown for the phrase in focus (0022 section 5), and the span Play and Loop take for the
/// selection (#533 3). It owns this state and the rules of its own that need only the selection (SelectionModel, which it
/// reads): the play range, the phrase the card is, and where it is (`place`, which the interface's `words` say); since S4b
/// the version's notes to hear, read for the version id the root hands in; since S7c whether Expand is open (`focused`);
/// and since v1.6 i-10b opening and leaving it on the page, the previous or the next phrase, the card engraved and the
/// version in focus, through the score it is given (`FocusScore`), as CheckModel does. The views observe this model. ADR
/// 0031, the notes of 2026-11-18 (S3, S4b, S7c) and v1.6 i-10b.
@MainActor
final class FocusModel: ObservableObject {
    /// The span play takes for a selection, and the selection it was taken for.
    struct PlayRange: Equatable {
        var selection: ScoreSelection
        var range: Range<Double>
    }

    /// The version shown, for the phrase in focus with no variation open: what Version plays, its name, and the bars of
    /// the phrase it has otherwise or that were taken from it.
    struct Version: Equatable {
        var id: String
        var name: String
        /// The version's notes over the whole piece in the score's time, for the player's second source.
        var notes: [PlaybackNote]
        /// Whether any of them start in the phrase: only then can it be heard there.
        var sounds: Bool
        /// The bars of the phrase the version has otherwise, the first of which Open in the draft goes to.
        var differing: [Int]
    }

    /// The selection read: what plays, and the unit the card is.
    private let selection: SelectionModel

    /// Whether Expand is open (0018 section 4, #521 19): the selection lifted into a card, the page dimmed behind it.
    @Published private(set) var focused = false
    /// Where Expand was opened from, which names the way back (#521 17): the score's «К странице», the roll's «Свернуть».
    @Published private(set) var entry = ExpandEntry.notes
    /// Whether the card in focus shows the phrase as a roll (testing item 12): Notes | Piano roll in the focus bar, kept while
    /// the piece is open.
    @Published private(set) var asRoll = false
    /// What Play and Loop take for the selection: its span (Lead-in went in v0.5.6, #533 3).
    @Published private(set) var playRange: PlayRange?
    /// The version shown for the phrase in focus; nil out of focus or without a version.
    @Published private(set) var version: Version?
    /// How large the card's notes are, and its room as the page gives it.
    let large = LargeNotesModel()
    /// The name of the variation being tried, which the card in focus shows as an ossia above the phrase; nil for none.
    private var ossia: String?
    /// The version's notes as music-core gives them to play (`playback` of `version`), for the version they are of.
    private var versionPlayback: (id: String, semitones: Int, notes: [PlaybackNote])?
    /// The score Expand lifts its passages from, set by the root once it is made.
    weak var score: FocusScore?
    /// What the card says, in the interface's words, which the interface that opens the card gives; none until then.
    var words: (any FocusCardWords)?

    init(selection: SelectionModel, words: (any FocusCardWords)? = nil) {
        self.selection = selection
        self.words = words
        large.changed = { [weak self] in Task { await self?.engraveCard() } }
    }

    /// Notes | Piano roll on the card.
    func showAsRoll(_ roll: Bool) {
        asRoll = roll
    }

    /// The notes of the version (`id`) in the piece in the score's time, as music-core gives them to play, kept until the
    /// notes change (`forgetVersionNotes`); nil when another version's were read meanwhile.
    func versionNotes(of id: String, in piece: Int32) async -> [PlaybackNote]? {
        let semitones = score?.semitonesShown ?? 0
        if versionPlayback?.id != id || versionPlayback?.semitones != semitones {
            let request = facadeRequest(KeyChoice.fields(["of": "version", "id": id], moved: semitones))
            let answer = await PieceCore(piece: piece).playback(request)
            versionPlayback = (id, semitones, answer.value.map(PlaybackScore.init)?.notes ?? [])
        }
        return versionPlayback?.id == id && versionPlayback?.semitones == semitones ? versionPlayback?.notes : nil
    }

    /// The notes changed, or another piece is shown: a version's notes are read again when next heard.
    func forgetVersionNotes() {
        versionPlayback = nil
    }

    /// What play takes for the selection now: its span; none without a selection.
    func updatePlayRange() {
        guard let selected = selection.selection else {
            playRange = nil
            return
        }
        playRange = PlayRange(selection: selected, range: selected.onset..<selected.end)
    }

    /// The phrase the card is, or that holds its start.
    var unit: PhraseUnit? {
        guard let selected = selection.selection, let phrases = selection.phrases else { return nil }
        return phrases.unit(selected: selected) ?? phrases.unit(at: selected.onset)
    }

    /// A page-turn key or pedal pressed while the place is in focus (behavior.md, «Педаль и клавиатура», 4.2.3: there
    /// the pedal goes to the next and the previous place), told +1 or -1 to who owns the places' arrows (the piece's
    /// session); nil where none does, and the keys then do nothing in focus.
    var placeKeys: (@MainActor (Int) -> Void)?

    /// A page-turn key or pedal pressed in focus: forward (1) or back (-1), told to `placeKeys`.
    func placeKey(_ by: Int) {
        placeKeys?(by)
    }

    var canStepBack: Bool { (unit?.number ?? 1) > 1 }

    var canStepOn: Bool { unit.map { $0.number < (selection.phrases?.units.count ?? 0) } ?? false }

    /// Where the selection is ("bars 9–16 · phrase 3 of 16" in words), the bars alone for a passage that is not a unit; nil
    /// without a selection.
    var place: FocusPlace? {
        guard let selected = selection.selection else { return nil }
        let phrase = selection.phrases.flatMap { phrases in
            phrases.unit(selected: selected).map { FocusPlace.Phrase(name: $0.name, number: $0.number, count: phrases.units.count) }
        }
        return FocusPlace(passage: selected, phrase: phrase)
    }

    // MARK: - On the page (v1.6 i-10b, from ScoreController)

    /// Lifts the selection into focus (Expand, #521 19): the page dims, the card shows the selection's bars on their own, and
    /// the page neither scrolls nor takes the Pencil until the way back, which `entry` names (#521 17).
    func enter(from entry: ExpandEntry = .notes) {
        guard let score, score.shown, selection.selection != nil, !focused else { return }
        self.entry = entry
        focused = true
        score.holdPage(still: true)
        let request: [String: Any] = ["open": true, "label": words?.cardLabel(place) ?? "", "back": words?.back(to: entry) ?? ""]
        Task {
            let answer = try? await score.scorePage.call(.focus, request)
            updatePlayRange()
            if let card = CardLayout(answer) { large.open(card) }
            await engraveCard()
            await updateVersion()
        }
    }

    /// Expand on the roll drawer: the selection in focus as a roll, its way back Collapse (#521 17). Only with a selection
    /// (#521 19.1): without one the button says so instead (`showNotice`).
    func expandRoll() {
        guard selection.selection != nil else { return }
        showAsRoll(true)
        enter(from: .roll)
    }

    /// Back to the page, with the selection as it is: Back, a tap on the dimmed page, or Escape. No version for a phrase in
    /// focus any more.
    func leave() {
        guard focused else { return }
        focused = false
        version = nil
        score?.holdPage(still: false)
        Task {
            await score?.scorePage.send(.focus, ["open": false])
            updatePlayRange()
        }
    }

    /// The previous or the next phrase: the card moves on to it. Outside focus (the pill's arrows, #328) the page brings it
    /// into view.
    func step(_ direction: Int) {
        guard let score, let unit, let next = selection.phrases?.unit(unit.number + direction.signum()) else { return }
        Task {
            await score.selectPassage(from: next.selectableOnset, to: next.selectableEnd)
            if !focused { await score.reveal(next.selectableOnset) }
        }
    }

    /// The variation being tried shown as the card's ossia, or none: the card in focus is engraved again when it changed.
    func showOssia(_ name: String?) {
        guard name != ossia else { return }
        ossia = name
        if focused { Task { await engraveCard() } }
    }

    /// What the card is engraved of and for.
    private struct CardAsk: Equatable {
        let piece: Int32
        let selected: ScoreSelection
        let card: CardLayout
        let size: LargeSize
        /// The variation above the place, by its name.
        let ossia: String?
        /// Without a variation, another version of the piece stands above as the performer has it (0022, section 5).
        let version: VersionEntry?
        let semitones: Int
    }

    /// What the card would be engraved of now; nil out of focus.
    private var cardAsk: CardAsk? {
        guard focused, let score, let piece = score.pieceId, let selected = selection.selection, let card = large.card else { return nil }
        return CardAsk(piece: piece, selected: selected, card: card, size: large.size, ossia: ossia,
                       version: ossia == nil ? score.versionShown : nil, semitones: score.semitonesShown)
    }

    /// Engraves the selection's bars for the card's room and shows them on the card; until they are ready the card keeps
    /// the notes it has.
    func engraveCard() async {
        guard let ask = cardAsk else { return }
        let engraved = await MusicCore.run {
            Engraver.cardNotation(piece: ask.piece, firstBar: ask.selected.firstBar, lastBar: ask.selected.lastBar,
                                  ossia: ask.ossia != nil, version: ask.version?.id, semitones: ask.semitones)
                .flatMap { LargeNotes.engrave($0, on: ask.card, size: ask.size, language: AppLanguage.current) }
        }
        // Stepped on, left, or anything of it changed while it engraved: the newer call shows its own.
        guard ask == cardAsk, case .success(let notes) = engraved else { return }
        let card = notes.engraving
        let timemap = (try? JSONSerialization.jsonObject(with: Data(card.timemap.utf8))) ?? []
        let label = ask.ossia.flatMap { words?.ossiaLabel(variation: $0) } ?? ask.version.flatMap { words?.ossiaLabel(version: $0.name) } ?? ""
        let ossias = card.ossias.map { ["staves": $0.staves, "prefix": $0.prefix, "label": label, "added": $0.added] as [String: Any] }
        large.show(notes.fit)
        await score?.scorePage.send(.card, ["pages": card.pages, "timemap": timemap, "start": ask.selected.onset, "ossias": ossias])
    }

    /// The version for the phrase in focus: its notes to hear, and the bars of the phrase it has otherwise.
    func updateVersion() async {
        guard focused, let score, let piece = score.pieceId, let selected = selection.selection, let shown = score.versionShown else {
            version = nil
            return
        }
        guard let notes = await versionNotes(of: shown.id, in: piece), focused, selection.selection == selected, score.versionShownId == shown.id else { return }
        let bars = selected.firstBar...selected.lastBar
        version = Version(
            id: shown.id, name: shown.name, notes: notes,
            sounds: notes.contains { $0.onset >= selected.onset && $0.onset < selected.end },
            differing: score.versionDiffering.filter { bars.contains($0) }
        )
    }
}
