import SwiftUI

/// The guitar view on the score (version 1.9, и-1; ADR 0038; UX «Гитара в приложении» 1а/3а): the piece's choice in
/// «Инструмент» (`GuitarChoice`, kept on this iPad for the piece), what the account allows of it (Pro, 2б), and the guitar
/// version on the page: music-core's `guitar.view` engraved by Verovio as the notes are, so the pages turn, the selection
/// and the playheads work on it as on the piano's. Versions laid out are kept by their request and options until the notes
/// change. Offered on the piece's own notes only (a project id to keep the choice by), not on a view shown over it. On a
/// guitar draft's view (v1.9 и-4) the version is the draft's, `drafts.guitar`, with the places the player chose, and it
/// sounds as the draft's version.
@MainActor
final class GuitarViewModel: ObservableObject {
    /// The piece's choice, as the player made it.
    @Published private(set) var choice = GuitarChoice()
    /// Whether the account allows the guitar's Pro part, as the screen reads the account's plan (the same plan as scanning,
    /// the version plan's decision 2).
    @Published private(set) var pro = false
    /// The guitar version on the page; nil on the piano's notes, or when it could not be laid out.
    @Published private(set) var shown: GuitarViewAnswer?
    /// «Гриф» for the version on the page (v1.9 и-2), made with it; nil with it.
    private(set) var fretboard: Fretboard?
    /// The card open at a tablature's note or a chord name tapped on the page (v1.9 и-3, GuitarCards.swift); nil for none.
    @Published private(set) var card: GuitarCard?
    /// The facts of the version on the page, told whenever they change (none on the piano's notes): Insights lists them
    /// (`InsightsController.showGuitar`, wired by the workspace).
    var factsShown: (@MainActor ([GuitarViewAnswer.Fact]) -> Void)?
    /// A Pro choice was asked of an account without Pro: the menu says why, until the next choice.
    @Published private(set) var proAsked = false
    /// The choice before a trial of Insights («Без каподастра», «Ниже по грифу», v1.9 и-4), which «Как было» puts back; nil
    /// with no trial on.
    @Published private(set) var tried: GuitarChoice?
    /// The guitar draft on its view (v1.9 и-4): the version shown is `drafts.guitar`'s for it; nil on the piece's notes.
    private(set) var draft: String?
    /// The piece's project id, by which the choice is kept; nil where the guitar is not offered.
    private var key: String?
    private let defaults: UserDefaults
    /// The versions laid out, by their request and options, the newest last; those that could not be, not asked again
    /// until the notes change (as «Ноты крупнее» keeps its failures), so the problem line says it once.
    private var made: [(key: String, answer: GuitarViewAnswer, engraving: Engraving)] = []
    private var failed: Set<String> = []
    private static let kept = 4
    /// The request of the version on the page, nil for the piano's notes: a render that shows another lands on the place.
    private var drawn: String?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// What the page shows and the player hears: the choice as the account allows it; a guitar draft's version as it is
    /// kept (saved content, shown whatever the plan).
    var allowed: GuitarChoice { draft == nil ? choice.allowed(pro: pro) : choice }
    /// What sounds: the guitar version on the page, nil while the piano's notes show; on a guitar draft's view the draft's
    /// version (its level, fingering and capo; a string chosen never changes a pitch), so «Голоса» apply there too.
    var sounding: GuitarPlay? { shown == nil ? nil : allowed.play }
    /// The version on the page as a guitar draft keeps it (its level, fingering and the capo it uses), for the draft a note
    /// moved goes into (`SourceLayers.latestGuitarDraft`); nil on the piano's notes.
    var version: GuitarDraftVersion? {
        guard let shown, allowed.guitar else { return nil }
        return GuitarDraftVersion(level: allowed.level, strategy: allowed.strategy, capo: shown.capo.fret)
    }

    /// Whether «Инструмент» is offered: on the piece's own notes, and on a guitar draft's view for its notation alone.
    var offered: Bool { key != nil || draft != nil }

    /// Another piece in the controller: its choice as this iPad kept it, by `id` (its project id); none, the piano and no
    /// choice (a view shown over the piece).
    /// A guitar draft's view (`shownDraft` with its version) shows the draft for the guitar.
    func open(_ id: String?, draft shownDraft: DraftViewAnswer.Draft? = nil) {
        key = id
        // The same draft opened again after a step keeps the notation chosen on its view.
        let display = shownDraft?.id != nil && shownDraft?.id == draft ? choice.display : .both
        draft = shownDraft?.guitar == nil ? nil : shownDraft?.id
        if let version = shownDraft?.guitar {
            // «Пальцы» as on the view it opens from, the piece's guitar view or the draft's before a step (E-fingering-19).
            choice = GuitarChoice(instrument: .guitar, level: version.level, capo: version.capo, display: display, strategy: version.strategy, fingers: choice.fingers)
        } else {
            choice = id.map { GuitarChoice.saved($0, in: defaults) } ?? GuitarChoice()
        }
        proAsked = false
        tried = nil
        show(nil, fingers: false)
        card = nil
        drawn = nil
        forgetLayouts()
    }

    /// The notes changed: each version is worked out again when next shown.
    func forgetLayouts() {
        made = []
        failed = []
    }

    /// The player's `change` of the choice (one field, as the menu makes it): kept for the piece at once. Made to what
    /// shows (`allowed`), one that asks for a Pro part on an account without it is not taken, and `proAsked` says why; false
    /// then: so a Pro part kept from before, which does not show without Pro, asks for Pro when tapped again (E-guitar-3).
    /// A Pro part chosen while the account had Pro stays as it was through another change (the notation, the instrument),
    /// so it shows again once the plan allows it (E-guitar-4).
    @discardableResult
    func choose(_ change: (inout GuitarChoice) -> Void) -> Bool {
        var asked = allowed
        change(&asked)
        guard pro || !asked.asksPro(from: allowed) else {
            proAsked = true
            return false
        }
        var next = choice
        change(&next)
        proAsked = false
        tried = nil
        choice = next
        if let key { next.keep(key, in: defaults) }
        return true
    }

    /// A trial of Insights tried on the page (v1.9 и-4): chosen as the menu would choose it (Pro weighed, `proAsked` saying
    /// why not), the choice before it kept for «Как было». False when it was not taken.
    func tryOut(_ trial: GuitarTrial) -> Bool {
        let before = choice
        guard choose(trial.apply) else { return false }
        tried = before
        return true
    }

    /// «Как было»: the choice before the trial, kept for the piece again.
    func takeTrialBack() {
        guard let before = tried else { return }
        tried = nil
        choice = before
        if let key { before.keep(key, in: defaults) }
    }

    /// A Pro action («Сохранить для гитары») tapped without Pro: the menu says why, as for a Pro choice.
    func refuseWithoutPro() {
        proAsked = true
    }

    /// The account's plan read again.
    func allow(pro: Bool) {
        self.pro = pro
        if pro { proAsked = false }
    }

    /// The `guitar.view` request for what is allowed, titled as the piece, the notes `semitones` from the written ones (the
    /// key shown, v1.10); nil on the piano. On a guitar draft's view, `drafts.guitar`'s: the draft, the notation and the
    /// title (a draft keeps its own key). Either with "fingers" while «Пальцы» is on (v1.10), so a request without them
    /// stays as before.
    func request(title: String, semitones: Int = 0) -> String? {
        let allowed = allowed
        var view: [String: Any] = ["display": allowed.display.rawValue, "title": title]
        if allowed.fingers { view["fingers"] = true }
        if let draft { return facadeRequest(view.merging(["draft": draft]) { _, new in new }) }
        guard let play = allowed.play else { return nil }
        return facadeRequest(KeyChoice.fields(play.fields.merging(view) { _, new in new }, moved: semitones))
    }

    /// Whether the version for `request` could not be worked out or laid out with `options` since the notes last changed.
    func hasFailed(_ request: String, options: String) -> Bool {
        failed.contains(request + options)
    }

    /// The guitar version for `request` laid out with the page's `options` (and room for its legend), made once and kept;
    /// a failure is kept too (`hasFailed`).
    func engraving(_ request: String, options: String, of piece: Int32, text: UIText) async -> Result<(GuitarViewAnswer, Engraving), EngraveError> {
        let key = request + options
        if let kept = made.first(where: { $0.key == key }) { return .success((kept.answer, kept.engraving)) }
        let core = PieceCore(piece: piece)
        let asked = draft == nil ? await core.guitarView(request) : await core.draftGuitar(request)
        guard let answer = asked.value else {
            failed.insert(key)
            return .failure(EngraveError(message: text["guitar.notLaidOut"]))
        }
        let laid = Engraver.guitar(options, legend: answer.hasLegend)
        let mei = answer.mei
        let language = text.language
        let engraved = await MusicCore.run { Engraver.layOut(mei: mei, options: laid, language: language) }
        guard case .success(let engraving) = engraved else {
            failed.insert(key)
            return engraved.map { (answer, $0) }
        }
        made.append((key, answer, engraving))
        if made.count > Self.kept { made.removeFirst() }
        return .success((answer, engraving))
    }

    /// The pages a render shows, the guitar version's (`answer` with its `request`) or the piano's (nil): changed too when
    /// they are another version's than the page showed, so the render lands on the place kept as it changed. The version
    /// is shown (`show`: its facts told when they change), and a card at another version's note or chord goes.
    func showing(_ pages: ShownPages, answer: GuitarViewAnswer?, request: String?) -> ShownPages {
        // «Пальцы» as this version was asked with them (`request`, made by `request(title:semitones:)`), not as the switch
        // stands now: the board matches the page.
        let fingers = request.flatMap(facadeObject)?["fingers"] as? Bool
        show(answer, fingers: fingers == true)
        let changed = request != drawn
        drawn = request
        // A card at a note or a chord of another version (or of the piano's notes) goes.
        if changed { card = nil }
        return ShownPages(pages: pages.pages, timemap: pages.timemap, screen: pages.screen, changed: pages.changed || changed)
    }

    /// A tablature's note tapped on the page (`id`, the piece's note it stands for; `point`, its bottom left): its card opens
    /// there with its place and the others it could take. False when the version on the page has no such note.
    @discardableResult
    func pickNote(_ id: String, at point: CGPoint) -> Bool {
        guard let note = shown?.notes.first(where: { $0.id == id }) else { return false }
        card = GuitarCard(subject: .note(note), at: point)
        return true
    }

    /// A chord name tapped (`index`, its place among the answer's chords; `point`, its bottom left): its card opens there
    /// with the shape the hand holds and the chord it sounds. False when the version on the page has no such chord.
    @discardableResult
    func pickChord(_ index: Int, at point: CGPoint) -> Bool {
        guard let shown, shown.chords.indices.contains(index) else { return false }
        let chord = shown.chords[index]
        card = GuitarCard(subject: .chord(chord, shape: shown.shapes.first(where: { $0.name == chord.shape }), capo: shown.capo.fret), at: point)
        return true
    }

    /// The mark of the card open moved on the page (`point`, its bottom left now): the card goes with it. False with none.
    func moveCard(to point: CGPoint) -> Bool {
        guard card != nil else { return false }
        card?.at = point
        return true
    }

    /// The card at a note or a chord put away: a tap beside it, its mark gone from sight, another card opened.
    func closeCard() {
        card = nil
    }

    /// The version `answer` on the page, its «Гриф» made with it, showing the fingers as the request it was asked with said
    /// «Пальцы» (v1.10: the choice's, its one owner, on a draft's view too, read from that request so the board and the
    /// page always match while a render for a newer choice is on its way); its facts told (`factsShown`) when they change.
    private func show(_ answer: GuitarViewAnswer?, fingers: Bool) {
        let before = shown?.facts ?? []
        shown = answer
        fretboard = answer.map { Fretboard($0, fingers: fingers) }
        let facts = answer?.facts ?? []
        if facts != before { factsShown?(facts) }
    }

    /// What the page is told after each render: the view on or off, the legend with its caption in the interface's
    /// words, how many chord names there are and which the engine is unsure of. A capo with no chords (a level without
    /// them, the capo set by hand) is said alone, «Каподастр: 3 лад», since the tablature's frets count from it (UX 1а).
    func page(_ text: UIText) -> [String: Any] {
        guard let shown else { return ["on": false] }
        // The notes the player put on another string in a guitar draft, plum as a draft's step taken (v1.9 и-4).
        var told: [String: Any] = ["on": true, "chords": shown.chords.count, "uncertain": shown.uncertain, "moved": shown.moved]
        if shown.hasLegend {
            let fret = String(shown.capo.fret)
            let capo = shown.capo.fret > 0 ? text.format("guitar.legendCapo", fret) : text["guitar.legendNoCapo"]
            told["legend"] = [
                "caption": shown.shapes.isEmpty ? text.format("guitar.capoCaption", fret) : text.format("guitar.legendCaption", capo),
                "shapes": shown.shapes.map { shape -> [String: Any] in
                    var drawn: [String: Any] = ["name": shape.name, "frets": shape.frets.map { $0.map { $0 as Any } ?? NSNull() }, "baseFret": shape.baseFret]
                    if let sounds = shown.sounds(shape) { drawn["sounds"] = sounds }
                    return drawn
                },
            ]
        }
        return told
    }
}

/// ScoreController's part of the guitar view: the choice applied, the pages a render shows for it, and the page told.
extension ScoreController {
    /// The player's choice in «Инструмент» (`GuitarViewModel.choose`): what is allowed of it laid out again, landing on
    /// the page in view, as a new layout of «Ноты крупнее» does (E-score-17).
    func chooseGuitar(_ change: (inout GuitarChoice) -> Void) {
        let before = guitar.allowed
        guard guitar.choose(change), guitar.allowed != before else { return }
        notesShownChanged()
    }

    /// The account's plan read again: what it allows of the choice shows.
    func allowGuitar(pro: Bool) {
        let before = guitar.allowed
        guitar.allow(pro: pro)
        if guitar.allowed != before { notesShownChanged() }
    }

    /// A trial of Insights' «Гитара» (v1.9 и-4): the version shown as the trial asks, landing on the page in view.
    func tryGuitar(_ trial: GuitarTrial) {
        let before = guitar.allowed
        guard guitar.tryOut(trial), guitar.allowed != before else { return }
        notesShownChanged()
    }

    /// «Как было» after a trial: the version shown before it.
    func takeGuitarTrialBack() {
        let before = guitar.allowed
        guitar.takeTrialBack()
        if guitar.allowed != before { notesShownChanged() }
    }

    /// The notes shown changed, another instrument or key (v1.10): laid out again, landing on the page in view. The Pen goes
    /// off on notes that are not the written ones (`penRefusal`): the player's marks belong to those.
    func notesShownChanged() {
        // `penRefusal` reads the version on the page, which the render sets only after this: the choice says it now.
        if (guitar.allowed.guitar || keyModel.moved) && penModel.penOn { penModel.penOn = false }
        guard shown, let piece else { return }
        Task {
            largerNotes.landing = await firstTick(onPage: pages.first)
            guard self.piece?.id == piece.id else { return }
            scheduleRender()
        }
    }

    /// The guitar version's pages for a render, laid out as the piano's would be (A4, or for the screen at the piece's
    /// «Ноты крупнее»); nil on the piano, or when it cannot be laid out, so the piano's show. The problem line says so once:
    /// a failure already known is not asked again until the notes change (E-guitar-6), as `notesPages` does.
    func guitarPages(_ piece: OpenPiece, options: String?, evenBars: Bool) async -> ShownPages? {
        guard let request = guitar.request(title: piece.title, semitones: keyModel.shown) else { return nil }
        let options = options ?? Engraver.a4(evenBars: evenBars)
        guard !guitar.hasFailed(request, options: options) else { return nil }
        let made = await guitar.engraving(request, options: options, of: piece.id, text: text)
        switch made {
        case let .success((answer, engraving)):
            return guitar.showing(largerNotes.showing(options, engraving), answer: answer, request: request)
        case .failure(let error):
            showProblem(error.message)
            return nil
        }
    }

    /// A guitar version's tablature note or chord name tapped on the page (v1.9 и-3): any card at a mark goes, and the
    /// note's or the chord's opens at it (`GuitarViewModel.pickNote`, `pickChord`).
    func pickOnGuitar(_ event: PageEvent) {
        closeCardAtMark()
        switch event {
        case let .tabNote(id, left, bottom, _):
            guitar.pickNote(id, at: CGPoint(x: left, y: bottom))
        case let .chordName(index, left, bottom, _):
            guitar.pickChord(index, at: CGPoint(x: left, y: bottom))
        default:
            break
        }
    }

    /// The page told the guitar view after a render (`page-guitar.ts`).
    func sendGuitarNow() async {
        await scorePage.send(.guitar, guitar.page(text))
    }
}

/// The workspace's part of the guitar view: the player follows the page.
extension ScoreWorkspace {
    /// The guitar version on the page sounds as music-core plays it, with the guitar (`Player.instrument`, v1.9 з-1); the
    /// piano's notes with the piano. What plays or loops carries on.
    func guitarSounds(_ play: GuitarPlay?) {
        player.guitar = play
        player.instrument = play == nil ? .piano : .guitar
    }
}
