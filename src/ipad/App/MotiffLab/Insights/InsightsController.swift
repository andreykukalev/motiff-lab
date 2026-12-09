import Combine
import Foundation

/// The Insights stream's state and its rules (0018 section 6): what music-core understood about the selection, the lens
/// the filter chips narrow it to, the lenses under Details opened, the facts whose Evidence is open, and the fact whose
/// places are ringed on the score and lit on the roll, or one place of it. A fact's Try opens the ways music-core offers
/// for it; a way sounds at once (facade `try`, then the piece with the variation in place, `playback` of `inPlace`), and
/// the row that holds it can Keep it as an idea (`idea.keep`) or Leave it (`variation.clear`); the ideas kept (`ideas`)
/// show at the stream's top on the phrase of their anchor (#318). While a guitar version is on the page, how the engine
/// made it is the stream's «Гитара» group (`guitar`, v1.9 и-3), its own lens. Each state is written only
/// by its methods here; the views (InsightsStream.swift, FactRow.swift, KeyCircleCard.swift) show it and call
/// them, and the score's workspace hands in the callbacks to the player. No view and no player belong here.
@MainActor
final class InsightsController: ObservableObject {
    struct Choice: Equatable {
        var fact: Fact
        /// The one place chosen, by its index; nil for all of them.
        var place: Int?
        /// A place of the circle of fifths opened from the fact: a chord, or the notes outside the scale.
        var custom: Fact.Place? = nil

        var places: [Fact.Place] {
            if let custom { return [custom] }
            return place.map { [fact.places[$0]] } ?? fact.places
        }
    }

    @Published private(set) var understanding: Understanding?
    /// The facts of the guitar version on the page, how the engine made it (`guitar.view`), whatever is selected; none on
    /// the piano's notes. Told by the workspace as the version shown changes (`showGuitar`).
    @Published private(set) var guitar: [Fact] = []
    /// The facts of the fingering suggestion on the page, how its way was chosen (`fingering.suggest`, v1.10); none while
    /// none shows. Told by the workspace as the way shown changes (`showFingering`).
    @Published private(set) var fingering: [Fact] = []
    @Published private(set) var loading = false
    @Published private(set) var problem: String?
    /// The lens the filter chips narrow the stream to; nil for all of them.
    @Published private(set) var lens: String?
    @Published private(set) var evidence: Set<String> = []
    /// The lenses under Details the player opened; the others are folded to their name and count.
    @Published private(set) var expanded: Set<String> = []
    @Published private(set) var chosen: Choice?
    /// The facts whose Try is open, listing their ways.
    @Published private(set) var tryOpen: Set<String> = []
    /// The way being tried, on the row of the fact it came from.
    @Published private(set) var trial: Trial?
    /// A way music-core is working out, by its id.
    @Published private(set) var starting: String?
    /// The circle of fifths for the selection (facade `circle`), read when it is first opened.
    @Published private(set) var circle: KeyCircle?
    /// The fact whose row holds the circle, opened with On the circle; nil when it is closed.
    @Published private(set) var circleFor: String?
    /// The ideas kept with the project (facade `ideas`), read with the stream and answered again by each Keep.
    @Published private(set) var ideas: [KeptIdea] = []
    /// Whether the piece keeps ideas to read: not a view only shown (a draft's view, other Notes), whose `ideas` music-core
    /// refuses (read-only); the workspace sets it as it wires the controller.
    var keepsIdeas = true

    /// A way tried: the fact it came from, the way, what changed in music-core's words, where the variation ends, and
    /// whether it was kept.
    struct Trial: Equatable {
        /// The fact the way came from; empty for one the map started.
        var factId: String
        var way: Fact.Try
        var explanation: String
        var end: Double
        var kept = false
    }

    /// A place chosen on its own: playback moves to its start.
    var placeChosen: (@MainActor (Double) -> Void)?
    /// A way tried: the piece with the variation in place, to hear at once, and where the variation ends.
    var variationReady: (@MainActor (_ notes: [PlaybackNote], _ end: Double) -> Void)?
    /// How many semitones from the written notes the notes sound (v1.10, the score's `KeyViewModel.shown`, wired by the
    /// workspace): a way tried sounds in the key shown, as the card's ossia shows it; nil, as written.
    var keyShown: (@MainActor () -> Int)?
    /// Whether the door «Сам» has closed the selection's notes (v1.18, the workspace's `ClosedNotes`): its lens is offered.
    var closedShown: (@MainActor () -> Bool)?
    /// The variation left: the original sounds again.
    var variationLeft: (@MainActor () -> Void)?
    /// Hear the scale on the circle: the scale's notes, played once where they sound.
    var scaleReady: (@MainActor (_ notes: [PlaybackNote], _ range: Range<Double>) -> Void)?
    /// Stop the scale before its end.
    var scaleStop: (@MainActor () -> Void)?
    /// An idea kept: music-core attached it to its phrase's anchor (#318), minted for it when the phrase had none, so the
    /// phrases are to be read again.
    var ideaKept: (@MainActor () -> Void)?
    /// Whether the scale sounds now: its button then stops it. The player's, told by `hearingAloneChanged`.
    @Published private(set) var scaleHeard = false
    /// «Слушать подряд» (v1.17): the places of the harmony's returns to hear in turn, through the workspace's player.
    var placesInTurn: (@MainActor (_ places: [Range<Double>]) -> Void)?
    /// Its Stop.
    var placesInTurnStop: (@MainActor () -> Void)?
    /// The place of the harmony's returns sounding in turn, by its index; nil while none. The workspace's `PlacesInTurn`,
    /// told by `inTurnChanged`.
    @Published private(set) var inTurn: Int?

    private var understood: ScoreSelection?
    private var piece: Int32 = 0
    /// Keep is on its way to music-core: a second tap meanwhile keeps nothing more (E-insights-3).
    private var keeping = false
    /// Counts each other selection read and each variation left: a way still being made when it moves on is left,
    /// whether the sheet is open or not (E-insights-2).
    private var generation = 0

    /// Reads the selection's facts from music-core; again only when the selection is another one, or `again` (`reread`).
    func load(piece: Int32, selection: ScoreSelection?, again: Bool = false) async {
        self.piece = piece
        guard again || selection != understood || (selection != nil && understanding == nil && !loading) else { return }
        let reads = !(selection?.noteIds.isEmpty ?? true)
        // Reading from the first step, before any wait (a trial left), so a second load meanwhile passes by the guard.
        loading = reads
        if selection != understood {
            generation += 1
            // E-insights-8: the facts shown are another passage's; they go, so the stream shows it reads the new one rather
            // than offering Try or places on facts of a passage no longer selected (the sheet reopened on another selection).
            understanding = nil
        }
        understood = selection
        chosen = nil
        evidence = []
        expanded = []
        circle = nil
        circleFor = nil
        tryOpen = []
        problem = nil
        // A variation belongs to the passage it was tried on.
        if trial != nil { await leave() }
        guard reads, let selection else {
            understanding = nil
            await loadIdeas(of: piece)
            return
        }
        await loadIdeas(of: piece)
        let answer = await understand(piece)
        // The selection moved on while music-core read it: the newer call shows its own.
        guard understood == selection else { return }
        loading = false
        understanding = Understanding(answer: answer)
        if understanding == nil {
            problem = facadeObject(answer)?["message"] as? String
        }
        if let lens, !lenses.contains(lens) {
            self.lens = nil
        }
    }

    /// music-core's reading of the selection, its signs those drawn in the key shown (`keyShown`, v1.16), «Сам»'s notes
    /// named as the roll names them (v1.18).
    private func understand(_ piece: Int32) async -> String {
        let request = facadeRequest(KeyChoice.fields(["naming": DeviceSettings.shared["notes.naming"]], moved: keyShown?() ?? 0))
        return await MusicCore.run { PieceCore(piece: piece).send(.understand, request) }
    }

    /// The hint «Ритм» of «Сам» (v1.18, the lead's decision 14): music-core's MEI of the selection's rhythm without pitch, a
    /// line for each hand or only `right`'s (true) or the left's (false), with the doubt of its notes; nil where it cannot.
    func rhythm(right: Bool?) async -> TryFirst.Rhythm? {
        let piece = piece
        let fields: [String: Any] = right.map { ["hand": $0 ? "right" : "left"] } ?? [:]
        let request = facadeRequest(fields)
        let answer = await MusicCore.run { PieceCore(piece: piece).send(.tryFirstRhythm, request) }
        guard let object = facadeObject(answer), let mei = object["mei"] as? String, !mei.isEmpty else { return nil }
        return TryFirst.Rhythm(mei: mei, doubt: object["doubt"] as? String)
    }

    /// The key shown changed: the signs of «Как читать эти знаки», the harmony's returns and «Сам»'s hints are read again in it, the
    /// facts and a way tried left as they are (E-signs-4, E-harmony-6); a place of the returns chosen is put away, its
    /// rings with it, as its names changed. Changes `understanding`'s signs, returns and hints, and the choice.
    func rereadInKeyShown() async {
        guard let selection = understood, understanding != nil else { return }
        let answer = await understand(piece)
        guard understood == selection, let read = Understanding(answer: answer) else { return }
        if let chosen, chosen.fact == understanding?.returns { self.chosen = nil }
        understanding?.signs = read.signs
        understanding?.returns = read.returns
        understanding?.tryFirst = read.tryFirst
    }

    /// The guitar version shown on the page changed (`facts`, its facts; none for the piano's notes): the «Гитара» group
    /// lists them. A guitar fact chosen that the version no longer states is put away, its rings with it, and the filter
    /// to «Гитара» goes once there is none (E-guitar-21).
    func showGuitar(_ facts: [PlacedFact]) {
        guitar = facts.map { Fact(placed: $0, lens: Fact.guitarLens) }
        placedFactsChanged(guitar, in: Fact.guitarLens)
    }

    /// The fingering suggestion shown on the page changed (`facts`, its way's; none once it closes): the «Аппликатура» group
    /// lists them, as the guitar's (v1.10).
    func showFingering(_ facts: [PlacedFact]) {
        fingering = facts.map { Fact(placed: $0, lens: Fact.fingeringLens) }
        placedFactsChanged(fingering, in: Fact.fingeringLens)
    }

    /// An engine's facts in `shown` changed: one chosen that they no longer state is put away, its rings with it, and the
    /// filter to that lens goes once there is none.
    private func placedFactsChanged(_ facts: [Fact], in shown: String) {
        if let chosen, chosen.fact.lens == shown, !facts.contains(chosen.fact) {
            self.chosen = nil
        }
        if lens == shown, facts.isEmpty {
            lens = nil
        }
    }

    /// The ideas kept with `piece`, read again: with the stream, and when the phrase anchors changed, sheet open or not,
    /// whether or not the stream was read yet (an edit of the boundaries carries them and may join two into one, whose
    /// ideas then name the one kept). Kept as they were when the call is refused; none on a view only shown (`keepsIdeas`).
    func loadIdeas(of piece: Int32) async {
        guard keepsIdeas else { return }
        if let read = await PieceCore(piece: piece).ideas().value { ideas = read.ideas.map(KeptIdea.init) }
    }

    /// The ideas on the passage read, the strip at the stream's top (0018 section 6): each on the phrase of its anchor (#318,
    /// its number from the phrases' "anchors"), whatever bars it was kept on, when that phrase overlaps the passage; one
    /// attached to no phrase now (none, or one whose anchor no longer matches, E-insights-6) by its own bars.
    func ideasShown(on phrases: PiecePhrases?) -> [KeptIdea.Shown] {
        guard let passage = understood else { return [] }
        return ideas.compactMap { idea in
            let phrase = phrases?.unit(anchor: idea.anchor)
            let onset = phrase?.onset ?? idea.onset
            let end = phrase?.end ?? idea.end
            return onset < passage.end && passage.onset < end ? KeptIdea.Shown(idea: idea, phrase: phrase) : nil
        }
    }

    /// The same selection read again, when what its facts rest on changed: a note fixed, or a bar checked or to check again,
    /// so a fact on recognised notes still to check says so, or no longer does (#352). Nothing when nothing was read.
    func reread() async {
        guard let selection = understood, trial == nil else { return }
        // The same passage: a way being made for it stays.
        await load(piece: piece, selection: selection, again: true)
    }

    /// The claim tapped: its places are ringed; tapped again, they are cleared.
    func choose(_ fact: Fact) {
        chosen = chosen?.fact == fact ? nil : Choice(fact: fact)
    }

    /// A place chip: only that place is ringed and playback moves to its start; pressed again, all of them are.
    func choosePlace(_ index: Int, of fact: Fact) {
        if chosen?.fact == fact, chosen?.place == index {
            chosen = Choice(fact: fact)
            return
        }
        chosen = Choice(fact: fact, place: index)
        placeChosen?(fact.places[index].onset)
    }

    func clearChoice() {
        chosen = nil
    }

    /// Where else the selection's harmony is heard (music-core's "returns"), while the stream shows the harmony: all lenses
    /// or «Гармония» (v1.17, the «Понять» stream); nil otherwise or where music-core states none.
    var returnsShown: Fact? {
        guard lens == nil || lens == "harmony" else { return nil }
        return understanding?.returns
    }

    /// «Слушать подряд» (v1.17 plan item 1): the returns' places heard each once, in the piece's order; pressed while they
    /// sound, Stop. Asks the workspace's player.
    func hearInTurn() {
        if inTurn != nil {
            placesInTurnStop?()
            return
        }
        guard let places = understanding?.returns?.places, !places.isEmpty else { return }
        placesInTurn?(places.map { $0.onset..<$0.end })
    }

    /// The place sounding in turn changed (the workspace's `PlacesInTurn`): it is ringed on the score, as a place chosen is,
    /// without moving the playback the run holds; nil, the run ended, the rings stay where they are.
    func inTurnChanged(_ index: Int?) {
        inTurn = index
        guard let index, let returns = understanding?.returns, returns.places.indices.contains(index) else { return }
        chosen = Choice(fact: returns, place: index)
    }

    /// A filter chip: the stream narrows to its lens; pressed again, or All (nil), it lists every lens.
    func filter(_ lens: String?) {
        self.lens = self.lens == lens ? nil : lens
    }

    /// The stream opened on `lens` from elsewhere (v1.15, the selection's door «Как сыграть», `HowToPlay.lens`): it is set,
    /// never put away as a chip pressed again is.
    func show(lens: String) {
        self.lens = lens // E-howto-4: never toggled off
    }

    /// A lens's head under Details: its facts unfold, or fold back to its name and count.
    func fold(_ lens: String) {
        if !expanded.insert(lens).inserted { expanded.remove(lens) }
    }

    /// Whether the circle's scale sounds now (the player's `hearingAlone`, which the workspace follows).
    func hearingAloneChanged(_ alone: Bool) {
        scaleHeard = alone
    }

    /// The facts the circle of fifths opens from: the key and the chords.
    static func opensCircle(_ fact: Fact) -> Bool {
        fact.id == "key" || fact.id == "harmony.chords" || fact.id == "harmony.motion"
    }

    /// On the circle: the circle opens in the fact's row, read from music-core the first time; pressed again, it closes.
    func toggleCircle(_ fact: Fact) async {
        if circleFor == fact.id {
            circleFor = nil
            return
        }
        circleFor = fact.id
        // E-insights-1: what the last step's failure said goes with the next step.
        problem = nil
        guard circle == nil else { return }
        let piece = piece
        let selection = understood
        let answer = await MusicCore.run { PieceCore(piece: piece).send(.circle) }
        guard understood == selection else { return }
        circle = KeyCircle(answer: answer)
        if circle == nil {
            circleFor = nil
            problem = facadeObject(answer)?["message"] as? String
        }
    }

    /// A chip of the circle: its notes are ringed and playback moves to them; pressed again, they are put away.
    func chooseCirclePlace(_ place: Fact.Place, of fact: Fact) {
        if chosen?.custom == place {
            chosen = nil
            return
        }
        chosen = Choice(fact: fact, custom: place)
        placeChosen?(place.onset)
    }

    /// Hear the scale, which loops from the selection's start, or stop it while it sounds (testing, 2026-11-06: it went round with no way to stop it).
    func hearScale() {
        if scaleHeard {
            scaleStop?()
            return
        }
        guard let circle, let range = circle.scaleRange else { return }
        scaleReady?(circle.scale, range)
    }

    func toggleEvidence(_ fact: Fact) {
        if evidence.contains(fact.id) { evidence.remove(fact.id) } else { evidence.insert(fact.id) }
    }

    /// Try on a fact: its ways are listed, or put away.
    func toggleTry(_ fact: Fact) {
        if tryOpen.contains(fact.id) { tryOpen.remove(fact.id) } else { tryOpen.insert(fact.id) }
    }

    /// A way tried: music-core makes the variation, and the piece with it in place sounds at once. With no fact, a way the
    /// map's «Сыграть сразу» started (v1.15): the trial then stands at the stream's top, as one whose fact is filtered out.
    func tryWay(_ way: Fact.Try, of fact: Fact? = nil) async {
        guard starting == nil else { return }
        let piece = piece
        let generation = generation
        starting = way.id
        problem = nil
        let request = facadeRequest(["chip": way.id])
        let answer = await MusicCore.run { PieceCore(piece: piece).send(.tryWay, request) }
        guard let state = facadeObject(answer), state["error"] == nil, let result = state["result"] as? [String: Any] else {
            starting = nil
            // E-insights-2: a refusal for a passage no longer selected is not said over the next one's facts.
            if self.generation == generation { problem = facadeObject(answer)?["message"] as? String }
            return
        }
        let ends = (result["notes"] as? [[String: Any]] ?? []).compactMap { note -> Double? in
            guard let onset = (note["onset"] as? NSNumber)?.doubleValue, let duration = (note["duration"] as? NSNumber)?.doubleValue else { return nil }
            return onset + duration
        }
        let heard = await heardInPlace(on: piece)
        // E-insights-2: the selection moved on, or the variation was left, while music-core made it; it belongs to the
        // passage it was tried on (as `load` leaves a trial): it goes, and nothing sounds or shows it. `starting` is not
        // left on meanwhile, so no way shows as busy; it is cleared here, not on exit, as the next way may set it.
        guard self.generation == generation else {
            starting = nil
            _ = await MusicCore.run { PieceCore(piece: piece).send(.variationClear) }
            return
        }
        starting = nil
        guard let score = heard.value.map(PlaybackScore.init) else {
            problem = heard.message
            return
        }
        trial = Trial(factId: fact?.id ?? "", way: way, explanation: result["explanation"] as? String ?? "", end: ends.max() ?? 0)
        if let fact { tryOpen.remove(fact.id) }
        variationReady?(score.notes, ends.max() ?? 0)
    }

    /// The piece with the variation in place as it sounds, in the key shown (`keyShown`).
    private func heardInPlace(on piece: Int32) async -> PieceCore.Answer<PlaybackAnswer> {
        await PieceCore(piece: piece).playback(facadeRequest(KeyChoice.fields(["of": "inPlace"], moved: keyShown?() ?? 0)))
    }

    /// The way being tried as it sounds now, read again after the key shown changed (v1.10, E-key-12): the variation's notes
    /// for the player to take in place of those that sounded, so it plays on from where it is; nil with no trial, or when
    /// music-core answers nothing.
    func trialHeardAgain() async -> [PlaybackNote]? {
        guard trial != nil else { return nil }
        let generation = generation
        let heard = await heardInPlace(on: piece)
        guard trial != nil, self.generation == generation else { return nil }
        return heard.value.map(PlaybackScore.init)?.notes
    }

    /// Keeps the variation being tried as an idea, named after its way and filed with its fact (`idea.keep`).
    func keep() async {
        guard let trial, !trial.kept, !keeping else { return }
        keeping = true
        defer { keeping = false }
        // E-insights-1, as On the circle.
        problem = nil
        let piece = piece
        var fields: [String: Any] = ["name": trial.way.label, "now": ISO8601DateFormatter().string(from: Date())]
        if !trial.factId.isEmpty { fields["factId"] = trial.factId } // a way from the map has no fact to file it with
        let request = facadeRequest(fields)
        let answer = await MusicCore.run { PieceCore(piece: piece).send(.ideaKeep, request) }
        guard let kept = FacadeAnswer.decode(IdeasAnswer.self, answer, of: "idea.keep") else {
            problem = FacadeAnswer.message(answer)
            return
        }
        self.trial?.kept = true
        ideas = kept.ideas.map(KeptIdea.init)
        ideaKept?()
    }

    /// Leaves the variation: music-core forgets it, and the original sounds again.
    func leave() async {
        // E-insights-2: a way still being made is left too, wherever the leave comes from (another selection with the
        // sheet closed, Sources opened, the screen handed over).
        generation += 1
        guard trial != nil else { return }
        trial = nil
        // E-insights-1: Leave is a next step.
        problem = nil
        let piece = piece
        _ = await MusicCore.run { PieceCore(piece: piece).send(.variationClear) }
        variationLeft?()
    }

    func shows(_ fact: Fact) -> Bool {
        lens == nil || lens == fact.lens
    }

    /// The lenses the filter chips offer, in the stream's order: «Сам» first while the selection's notes are closed (v1.18),
    /// then «Как сыграть» once the selection is read (v1.15), the selection's that have facts, then «Гитара» while a guitar
    /// version shows and «Аппликатура» while a fingering suggestion does.
    var lenses: [String] {
        let closed = closedShown?() == true ? [TryFirst.lens] : []
        let read = understanding.map { closed + [HowToPlay.lens] + $0.lensesShown } ?? []
        return read + (guitar.isEmpty ? [] : [Fact.guitarLens]) + (fingering.isEmpty ? [] : [Fact.fingeringLens])
    }

    /// The fingering suggestion's facts the lens chosen shows, in music-core's order.
    var fingeringShown: [Fact] {
        fingering.filter { shows($0) }
    }

    /// The guitar version's facts the lens chosen shows, in music-core's order.
    var guitarShown: [Fact] {
        guitar.filter { shows($0) }
    }

    /// The facts under Main the lens chosen shows, in music-core's order.
    var mainShown: [Fact] {
        understanding?.mainFacts.filter { shows($0) } ?? []
    }

    /// The lenses under Details the lens chosen shows, those with facts not under Main, in the stream's order.
    var detailsShown: [String] {
        guard let understanding else { return [] }
        return understanding.lensesShown.filter { (lens == nil || lens == $0) && !understanding.facts(of: $0).isEmpty }
    }

    /// Whether a lens under Details is open: opened by the player or filtered to, or holding the fact chosen on the score
    /// or the trial when Main does not, so neither disappears.
    func opens(_ lens: String) -> Bool {
        if self.lens == lens || expanded.contains(lens) { return true }
        guard let understanding else { return false }
        let trialInMain = understanding.mainFacts.contains { trial?.factId == $0.id }
        return understanding.facts(of: lens).contains { chosen?.fact == $0 || (!trialInMain && trial?.factId == $0.id) }
    }

    /// Whether the fact the variation came from is filtered out: the trial then stays in reach at the top of the stream.
    var trialFilteredOut: Bool {
        guard let trial, let understanding else { return false }
        return !understanding.facts.contains { $0.id == trial.factId && shows($0) }
    }
}
