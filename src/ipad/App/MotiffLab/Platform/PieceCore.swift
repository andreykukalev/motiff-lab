import Foundation

/// The port to music-core for an open piece (decision record 0031 step 1b, blueprint 5.4, step B5, #654): every call the app
/// makes by name is named here or in PieceCoreCalls.swift and nowhere else (tests/shared/facade-calls-contract.test.mjs).
/// The calls whose answers are typed run through `MusicCore.run` and `MusicCore.call` and are decoded once into their
/// typed answer (PieceAnswers.swift) by `FacadeAnswer.decode`, which reports an answer that cannot be read; the others
/// (PieceCoreCalls.swift) answer the text, and move here with their typed answers, one answer at a time.
struct PieceCore: Sendable {
    /// The piece's number in the facade.
    let piece: Int32

    /// What music-core answered: the typed answer, nil for a refusal or an answer that cannot be read, and the text it came in.
    struct Answer<Value: Decodable & Sendable>: Sendable {
        let value: Value?
        let text: String

        init(_ text: String, of name: String) {
            self.text = text
            value = FacadeAnswer.decode(Value.self, text, of: name)
        }

        /// music-core's words in its answer ("message", a refusal's), nil without them.
        var message: String? { FacadeAnswer.message(text) }
    }

    /// `select`: the passage a request names (bars, a span, notes picked, narrowed by a filter).
    func select(_ request: String, isolation: isolated (any Actor)? = #isolation) async -> Answer<SelectionAnswer> {
        await typed("select", request)
    }

    /// `playback`: the piece's playback score; the request chooses one hand, or the piece with the variation being tried in
    /// place or another version's notes.
    func playback(_ request: String? = nil, isolation: isolated (any Actor)? = #isolation) async -> Answer<PlaybackAnswer> {
        await typed("playback", request)
    }

    /// `playback.clicks`: the metronome's click pattern (the request's "what", "clickBars" and "silentBars") over the bars
    /// the piece plays, for the engine clicking with the notes.
    func clicks(_ request: String, isolation: isolated (any Actor)? = #isolation) async -> Answer<ClicksAnswer> {
        await typed("playback.clicks", request)
    }

    /// `playback.chords`: the bars of `stretch` with the chord each sounds in «Аккорды по кругу» (2.0 stage 3), the chords
    /// of the key shown (`semitones` from the written notes) named in `language`.
    func chords(_ stretch: Range<Double>, semitones: Int, language: String,
                isolation: isolated (any Actor)? = #isolation) async -> Answer<ChordRoundAnswer> {
        await typed("playback.chords", facadeRequest(ChordRoundAnswer.fields(stretch, semitones: semitones, language: language)))
    }

    /// `playback.now` («Сыграть сразу»): what `stretch`, or the musician's own section that holds `cursor`, offers to play at once, in
    /// the key shown (`semitones` from the written notes) and named in `language`.
    func playNow(_ stretch: Range<Double>, cursor: Double?, semitones: Int, language: String,
                 isolation: isolated (any Actor)? = #isolation) async -> Answer<PlayNowAnswer> {
        await typed("playback.now", facadeRequest(PlayNowAnswer.fields(stretch, cursor: cursor, semitones: semitones, language: language)))
    }

    /// `structure` («Как устроена»): what the notes state, keys named as shown, `semitones` from the written notes.
    func structure(semitones: Int, isolation: isolated (any Actor)? = #isolation) async -> StructureAnswer? {
        await typed("structure", facadeRequest(KeyChoice.fields([:], moved: semitones))).value
    }

    /// `structure.count`: how much of the piece is new.
    func structureCount(isolation: isolated (any Actor)? = #isolation) async -> StructureCount? { await typed("structure.count", nil).value }

    /// `structure.guess`: the app's version of the piece's sections.
    func sectionGuess(semitones: Int, isolation: isolated (any Actor)? = #isolation) async -> SectionGuessAnswer? {
        await typed("structure.guess", facadeRequest(KeyChoice.fields([:], moved: semitones))).value
    }

    /// `metronome.clicks`, on piece 0: a bar of the request's "beats" beats of the metronome's click pattern, for the
    /// metronome clicking on its own; nil for a refusal or an answer that cannot be read.
    static func clickBar(_ request: String, isolation: isolated (any Actor)? = #isolation) async -> ClickBarAnswer? {
        await MusicCore.run { FacadeAnswer.decode(ClickBarAnswer.self, MusicCore.call(piece: 0, "metronome.clicks", request), of: "metronome.clicks") }
    }

    /// `recording.hints`, on piece 0: the hints to a stretch of a recording from the notes the request holds; nil for a refusal or an answer
    /// that cannot be read.
    static func recordingHints(_ request: String, isolation: isolated (any Actor)? = #isolation) async -> RecordingHintsAnswer? {
        await MusicCore.run { FacadeAnswer.decode(RecordingHintsAnswer.self, MusicCore.call(piece: 0, "recording.hints", request), of: "recording.hints") }
    }

    /// `recording.bars`, on piece 0: the chord, the melody and the bass of each bar of a stretch of a recording, from the notes heard in it
    /// that the request holds; nil for a refusal or an answer that cannot be read.
    static func recordingBars(_ request: String, isolation: isolated (any Actor)? = #isolation) async -> RecordingBarsAnswer? {
        await MusicCore.run { FacadeAnswer.decode(RecordingBarsAnswer.self, MusicCore.call(piece: 0, "recording.bars", request), of: "recording.bars") }
    }

    /// `guitar.view`: the piece's guitar version (ADR 0038, v1.9 и-1) for the request's level, capo, strategy, display and
    /// title, worked out from its notes and never saved.
    func guitarView(_ request: String, isolation: isolated (any Actor)? = #isolation) async -> Answer<GuitarViewAnswer> {
        await typed("guitar.view", request)
    }

    /// `drafts.guitar`: a guitar draft (v1.9 я-2, и-4) as `guitar.view` answers a piece, its notes where the draft keeps
    /// them; the request names the draft, the display and the title.
    func draftGuitar(_ request: String, isolation: isolated (any Actor)? = #isolation) async -> Answer<GuitarViewAnswer> {
        await typed("drafts.guitar", request)
    }

    /// `fingering.suggest`: the fingers the app suggests for a passage (ADR 0039, v1.10), worked out each time and never
    /// saved; the request names the passage, the hand size, the fingers the player fixed and the semitones shown.
    func fingeringSuggest(_ request: String, isolation: isolated (any Actor)? = #isolation) async -> Answer<FingeringAnswer> {
        await typed("fingering.suggest", request)
    }

    /// `reading.anchors` (2.0 stage 3): the notes of a passage with their names, the reference notes told.
    func readingAnchors(_ request: String, isolation: isolated (any Actor)? = #isolation) async -> Answer<ReadingAnchorsAnswer> {
        await typed("reading.anchors", request)
    }

    /// `notation`'s "key" (v1.10) for the notes moved `semitones` from the written ones: what «Тональность» names and its
    /// circle. Asked of the first bar alone, which music-core writes at once; the key is the piece's whatever the bars.
    func notationKey(_ semitones: Int, isolation: isolated (any Actor)? = #isolation) async -> Answer<NotationKeyAnswer> {
        await typed("notation", facadeRequest(KeyChoice.fields(["bars": ["first": 1, "last": 1]], moved: semitones)))
    }

    /// `roll`: the piano roll's data, its names as «Как называть ноты» says.
    func roll(_ request: String?, isolation: isolated (any Actor)? = #isolation) async -> Answer<RollAnswer> {
        await typed("roll", request)
    }

    /// `bars.earlier`: the numbers the piece's bars had before 1.28, for what this iPad kept by them.
    func earlierBars(isolation: isolated (any Actor)? = #isolation) async -> Answer<EarlierBars> {
        await typed("bars.earlier", nil)
    }

    /// `assistant.ready`: the questions the app answers itself about places, or about the whole piece without one, as the assistant
    /// reads them (`AssistantReadyAnswer`).
    func readyQuestions<Ready: Decodable & Sendable>(about places: [Range<Double>], isolation: isolated (any Actor)? = #isolation) async -> Answer<Ready> {
        await typed("assistant.ready", facadeRequest(["places": places.map { ["onset": Int($0.lowerBound), "end": Int($0.upperBound)] }]))
    }

    /// `rhythm.count`: the count over the notes («Счёт над нотами», 2.0 stage 3), the chosen place's or the whole piece's.
    func rhythmCount(ofPiece whole: Bool, isolation: isolated (any Actor)? = #isolation) async -> Answer<RhythmCountAnswer> {
        await typed("rhythm.count", facadeRequest(["whole": whole]))
    }

    /// `rhythm.hands`: a stretch's rhythm hand by hand («Ритм двух рук»).
    func rhythmHands(of stretch: Range<Double>, isolation: isolated (any Actor)? = #isolation) async -> Answer<RhythmHandsAnswer> {
        await typed("rhythm.hands", facadeRequest(["span": ["onset": Int(stretch.lowerBound), "end": Int(stretch.upperBound)]]))
    }

    /// `rhythm.place`: how the chosen place's rhythm is made («Как устроен ритм этого места»).
    func rhythmPlace(isolation: isolated (any Actor)? = #isolation) async -> Answer<RhythmPlaceAnswer> {
        await typed("rhythm.place", nil)
    }

    /// `ideas`: the ideas kept with the project.
    func ideas(isolation: isolated (any Actor)? = #isolation) async -> Answer<IdeasAnswer> {
        await typed("ideas", nil)
    }

    /// `sources.layers`: the piece's sources by the layers of decision record 0030 as the request's "device" sees them,
    /// with "here", the originals whose bytes the app keeps on this device.
    func sourceLayers(_ request: String, isolation: isolated (any Actor)? = #isolation) async -> Answer<SourceLayersAnswer> {
        await typed("sources.layers", request)
    }

    /// `sources.notes.removing`: what removing the notes `id` would take away and leave, nothing changed.
    func notesRemoving(_ id: String, isolation: isolated (any Actor)? = #isolation) async -> Answer<NotesRemovingAnswer> {
        await typed("sources.notes.removing", facadeRequest(["id": id]))
    }

    /// `drafts.sheet`: the «В черновик» sheet for the request's "span" of this piece's notes and its "part" (v1.1, ADR
    /// 0034): what can be taken, the piece's drafts and the place where the fragment is the same music. On notes opened
    /// only to be shown, the drafts are those of the piece they were opened from.
    func draftSheet(_ request: String, isolation: isolated (any Actor)? = #isolation) async -> Answer<DraftSheetAnswer> {
        await typed("drafts.sheet", request)
    }

    /// `drafts.findNewOnRecording`: what the card «Новый черновик» finds on the piece's recordings for the passage of the
    /// sheet's `request` (v1.5 d-11), nothing changed; asked on the piece the passage is selected on, as the sheet is.
    func draftNewRecording(_ request: String, isolation: isolated (any Actor)? = #isolation) async -> Answer<DraftNewRecordingAnswer> {
        await typed("drafts.findNewOnRecording", request)
    }

    /// `drafts.techniques`: the приёмы of the place `place` of the draft `draft` (v1.1, ADR 0034 section 4), asked on the
    /// piece the draft belongs to or on its view, which music-core answers for the piece it was opened from.
    func draftTechniques(draft: String, place: String, isolation: isolated (any Actor)? = #isolation) async -> Answer<DraftTechniquesAnswer> {
        await typed("drafts.techniques", facadeRequest(["draft": draft, "place": place]))
    }

    /// `drafts.seams`: the seams of the draft `draft` (v1.1, ADR 0034 section 5), asked on the piece it belongs to or on its
    /// view, which music-core answers for the piece it was opened from.
    func draftSeams(_ draft: String, isolation: isolated (any Actor)? = #isolation) async -> Answer<DraftSeamsAnswer> {
        await typed("drafts.seams", facadeRequest(["draft": draft]))
    }

    /// `drafts.findOnRecording`: what «Найти на записи» finds on the piece's recordings for the place `place` of the draft
    /// `draft` (v1.4, F2), nothing changed; asked on the piece the draft belongs to.
    func draftRecording(draft: String, place: String, isolation: isolated (any Actor)? = #isolation) async -> Answer<DraftRecordingAnswer> {
        await typed("drafts.findOnRecording", facadeRequest(["draft": draft, "place": place]))
    }

    /// `drafts.length`: how long the place `place` of the draft `draft` is in the bars of its source, and whether that can
    /// change (v1.4), nothing changed; asked on the piece the draft belongs to.
    func draftLength(draft: String, place: String, isolation: isolated (any Actor)? = #isolation) async -> Answer<DraftLengthAnswer> {
        await typed("drafts.length", facadeRequest(["draft": draft, "place": place]))
    }

    /// `drafts.carryPlaces`: the draft's other places the приём `technique` of the place `place` (read at the place's bar
    /// `bar`) can be carried to (v1.4), nothing changed; asked on the piece the draft belongs to.
    func draftCarryPlaces(draft: String, place: String, technique: Int, bar: Int, isolation: isolated (any Actor)? = #isolation) async -> Answer<DraftCarryPlacesAnswer> {
        await typed("drafts.carryPlaces", facadeRequest(["draft": draft, "place": place, "technique": technique, "bar": bar]))
    }

    /// `drafts.open`: the draft `draft` opened under a number of its own only to be shown ("readOnly"), with its places
    /// (v1.1, ADR 0034); asked on the piece it belongs to or on a view of it. The screen closes the number when it goes.
    func openDraft(_ draft: String, isolation: isolated (any Actor)? = #isolation) async -> Answer<DraftViewAnswer> {
        await typed("drafts.open", facadeRequest(["draft": draft]))
    }

    /// `drafts.open` with "variant": that variant of the draft alone, read-only (c-4b), as a приём is heard as the variant
    /// has it, and a row of the draft's sheet, "result" with its `place` too; the caller closes the number once heard. `inTurn` ("whole", "bars"): what is written in the place and the variant one after another.
    /// `offer`: the row is that of a try offered.
    func openVariant(_ variant: String, of draft: String, place: String? = nil, inTurn: String? = nil, offer: DraftOffer? = nil,
                     isolation: isolated (any Actor)? = #isolation) async -> Answer<DraftVariantAnswer> {
        let fields = ["variant": variant, "inTurn": inTurn].compactMapValues { $0 }
        return await typed("drafts.open", Self.request(draft, place: place, offer: offer, fields))
    }

    private static func request(_ draft: String, place: String?, offer: DraftOffer?, _ fields: [String: Any] = [:]) -> String {
        var fields = fields
        fields["draft"] = draft
        if let place { fields["place"] = place }
        if let offer { fields["offer"] = offer.foundation }
        return facadeRequest(fields)
    }

    /// `drafts.lanes`: the rows of the draft's sheet for its place `place`, its first when nil, with an `offer` in the place of the tries; nothing changes.
    func draftLanes(_ draft: String, place: String? = nil, offer: DraftOffer? = nil, isolation: isolated (any Actor)? = #isolation) async -> Answer<DraftLanesAnswer> {
        await typed("drafts.lanes", Self.request(draft, place: place, offer: offer))
    }

    /// `drafts.notation`: the notes of those rows.
    func draftNotation(_ draft: String, place: String, offer: DraftOffer? = nil, isolation: isolated (any Actor)? = #isolation) async -> Answer<DraftNotationAnswer> {
        await typed("drafts.notation", Self.request(draft, place: place, offer: offer))
    }

    /// `drafts.accompaniments`: the patterns an accompaniment of the place can be built by; nothing changes.
    func draftAccompaniments(_ draft: String, place: String, isolation: isolated (any Actor)? = #isolation) async -> Answer<DraftAccompanimentsAnswer> {
        await typed("drafts.accompaniments", Self.request(draft, place: place, offer: nil))
    }

    /// `drafts.standing`: the tries that stand in the piece; nothing changes.
    func standingTries(isolation: isolated (any Actor)? = #isolation) async -> Answer<StandingTriesAnswer> {
        await typed("drafts.standing", "{}")
    }

    /// `drafts.tryOffers`: what «Изменить пробу» can do with the row `variant`; nothing changes.
    func draftTryOffers(_ draft: String, place: String, variant: String, isolation: isolated (any Actor)? = #isolation) async -> Answer<DraftTryOffersAnswer> {
        await typed("drafts.tryOffers", facadeRequest(["draft": draft, "place": place, "variant": variant]))
    }

    /// `drafts.tryNotes`: what the musician changed by hand in the row `variant`, note by note; nothing changes.
    func draftTryNotes(_ draft: String, place: String, variant: String, isolation: isolated (any Actor)? = #isolation) async -> Answer<DraftTryNotesAnswer> {
        await typed("drafts.tryNotes", facadeRequest(["draft": draft, "place": place, "variant": variant]))
    }

    /// `drafts.proposal` (v1.2, the assistant in a draft): the draft as the assistant's proposal would leave it (`fields`:
    /// the draft, the place, the tool, its parameters and the role), opened under a number of its own only to be shown and
    /// answered as `drafts.open` («▶ После»); nothing is kept, and the caller closes the number once heard.
    func openProposal(_ fields: [String: Any], isolation: isolated (any Actor)? = #isolation) async -> Answer<DraftViewAnswer> {
        await typed("drafts.proposal", facadeRequest(fields))
    }

    /// The corrections calls (`CorrectionsSession` in Facade/Sessions, its adapter OpenPiece.Corrections.cs), every one
    /// answered with a bar's notes as `CorrectionsAnswer`: the request's "bar", the piece's first without one (0 for a pickup,
    /// within contract 16). The raw value is the call's name.
    enum Correction: String, Sendable {
        /// `corrections`: the bar's notes to correct.
        case bar = "corrections"
        /// Fix notes in Check: a note stepped, taken out, put back as imported; the last correction undone (in the note
        /// editor, its last edit).
        case change = "corrections.change", remove = "corrections.remove", revert = "corrections.revert", undo = "corrections.undo"
        /// The assistant's draft accepted, and undone whole (so is a scan's variant put in, `variant(_:)`).
        case acceptDraft = "corrections.acceptDraft", undoDraft = "corrections.undoDraft"
        /// «Мои правки»: the layer on or off; the corrections that no longer fit taken out.
        case layer = "corrections.layer", drop = "corrections.drop"
        /// The roll's note editor: the draft begun, a note set or added, every correction taken out, Cancel and Save.
        case begin = "corrections.begin", set = "corrections.set", add = "corrections.add", reset = "corrections.reset"
        case discard = "corrections.discard", save = "corrections.save"
    }

    /// `corrections` and `corrections.*`: the bar's notes, or a correction made and the bar's notes as they are then.
    func corrections(_ call: Correction, _ request: String, isolation: isolated (any Actor)? = #isolation) async -> Answer<CorrectionsAnswer> {
        await typed(call.rawValue, request)
    }

    /// `corrections.variant` (v1.3 i-2): another engine's reading of a scan's bar to check put in that bar as the player's
    /// corrections, undone whole by `.undoDraft`; the bar's notes as they are then.
    func variant(_ request: String, isolation: isolated (any Actor)? = #isolation) async -> Answer<CorrectionsAnswer> {
        await typed("corrections.variant", request)
    }

    /// `frame` (v1.8 з-5, decision record 0037): how the bars of the working notes, when heard in a recording, were
    /// written; "frame" null for notes not heard. A piece with no notes yet names the keys in `language`.
    func frame(language: String? = nil, isolation: isolated (any Actor)? = #isolation) async -> Answer<RecordingFrameAnswer> {
        await typed("frame", language.map { facadeRequest(["language": $0, "naming": NoteNaming.kept().rawValue]) })
    }

    /// `sources.notes.frame` (0037): the recording's notes ("id") written again on the frame from the Notes "reference"
    /// names, or by the recording with null, with what the player "entered"; music-core opens the piece again and answers
    /// it with "frame". Notes with corrections answer `unavailable` with the reason for the player.
    func writeFrame(_ request: String, isolation: isolated (any Actor)? = #isolation) async -> Answer<RecordingFrameWritten> {
        await typed("sources.notes.frame", request)
    }

    /// `lines` (decision record 0047) read where the core's thread already is, as the notes are engraved: the lines they
    /// stand on, nil for a refusal.
    func linesHere() -> LinesAnswer? {
        Answer<LinesAnswer>(MusicCore.call(piece: piece, "lines", nil), of: "lines").value
    }

    /// The same, for the screen.
    func lines(isolation: isolated (any Actor)? = #isolation) async -> Answer<LinesAnswer> {
        await typed("lines", nil)
    }

    /// `lines.numbers` there: the numbers of bars in a line that are offered, nil for a refusal.
    func linesNumbersHere() -> LinesNumbersAnswer? {
        Answer<LinesNumbersAnswer>(MusicCore.call(piece: piece, "lines.numbers", nil), of: "lines.numbers").value
    }

    /// `lines.set` there: the first bars of the lines and pages the notes were laid out on (`starts`, `pages`), which the
    /// piece keeps from then on; answered as `lines`, nil for notes that keep nothing (`readOnly`).
    func setLinesHere(_ fields: [String: Any]) -> LinesAnswer? {
        Answer<LinesAnswer>(MusicCore.call(piece: piece, "lines.set", facadeRequest(fields)), of: "lines.set").value
    }

    /// `lines.set` with what the musician chose (`choice` with `barsInLine`, `spacing`), kept in the project, which
    /// `project.save` writes; answered as `lines`.
    func setLines(_ fields: [String: Any], isolation: isolated (any Actor)? = #isolation) async -> Answer<LinesAnswer> {
        await typed("lines.set", facadeRequest(fields))
    }

    /// `lines.read`: the lines of the paper the notes were read from, out of its score read again (`musicXml`), or nothing when
    /// none could be read; answered as `lines`.
    func readLines(_ fields: [String: Any], isolation: isolated (any Actor)? = #isolation) async -> Answer<LinesAnswer> {
        await typed("lines.read", facadeRequest(fields))
    }

    /// `path` (v1.16, decision record 0040): the places the player worked at, named by music-core in `language`.
    func path(language: String, isolation: isolated (any Actor)? = #isolation) async -> Answer<PathAnswer> {
        await typed("path", facadeRequest(["language": language]))
    }

    /// `path.step`: the door `door` passed at `span` at `now` (the device's time, ISO 8601), kept in the project, which
    /// `project.save` writes; answered as `path`. A view only shown over the piece answers `readOnly` and keeps nothing.
    func keepPathStep(_ span: Range<Double>, door: String, now: String, language: String, isolation: isolated (any Actor)? = #isolation) async -> Answer<PathAnswer> {
        let fields: [String: Any] = ["span": ["onset": Int(span.lowerBound), "end": Int(span.upperBound)], "door": door, "now": now, "language": language]
        return await typed("path.step", facadeRequest(fields))
    }

    /// `recording.segments` (v2.0, decision record 0042, project file 24): the saved segments, marks and sound of the
    /// recording `original` (its id among the piece's originals), on a piece with notes, a PDF piece and one that is only
    /// its recording. This and the calls below answer the recording's whole state, and a change is kept in the project,
    /// which `project.save` writes; what music-core's rules refuse answers `badRequest` and changes nothing.
    func recordingWork(_ original: String, isolation: isolated (any Actor)? = #isolation) async -> Answer<RecordingWorkAnswer> {
        await typed("recording.segments", facadeRequest(["original": original]))
    }

    /// `recording.segment.add`: a segment from `startMs` to `endMs`, or with no end a mark at that point, made at `now`
    /// (the device's time, ISO 8601), named or not.
    func addRecordingSegment(_ original: String, startMs: Int, endMs: Int?, name: String?, now: String, isolation: isolated (any Actor)? = #isolation) async -> Answer<RecordingWorkAnswer> {
        let fields: [String: Any] = ["original": original, "startMs": startMs, "endMs": endMs ?? NSNull(), "name": name ?? NSNull(), "now": now]
        return await typed("recording.segment.add", facadeRequest(fields))
    }

    /// `recording.segment.add` with "restore": a segment or mark removed (`RecordingWorkAnswer.removed`) put back as it was.
    func restoreRecordingSegment(_ original: String, _ segment: RecordingWorkAnswer.Segment, isolation: isolated (any Actor)? = #isolation) async -> Answer<RecordingWorkAnswer> {
        let restore: [String: Any] = ["id": segment.id, "name": segment.name ?? NSNull(), "startMs": segment.startMs, "endMs": segment.endMs ?? NSNull(), "createdAt": segment.createdAt]
        return await typed("recording.segment.add", facadeRequest(["original": original, "restore": restore]))
    }

    /// `recording.segment.change`: the segment or mark `id` as it is to be now: its name (nil for none), its start and its
    /// end (nil makes it a mark at its start).
    func changeRecordingSegment(_ original: String, id: String, name: String?, startMs: Int, endMs: Int?, isolation: isolated (any Actor)? = #isolation) async -> Answer<RecordingWorkAnswer> {
        let fields: [String: Any] = ["original": original, "id": id, "name": name ?? NSNull(), "startMs": startMs, "endMs": endMs ?? NSNull()]
        return await typed("recording.segment.change", facadeRequest(fields))
    }

    /// `recording.segment.remove`: the segment or mark `id` removed, answered also as `removed`.
    func removeRecordingSegment(_ original: String, id: String, isolation: isolated (any Actor)? = #isolation) async -> Answer<RecordingWorkAnswer> {
        await typed("recording.segment.remove", facadeRequest(["original": original, "id": id]))
    }

    /// `recording.sound.set`: the settings given, each within `RecordingWorkAnswer.limits`; the others stay.
    func setRecordingSound(_ original: String, speedPercent: Int? = nil, semitones: Int? = nil, cents: Int? = nil, isolation: isolated (any Actor)? = #isolation) async -> Answer<RecordingWorkAnswer> {
        let settings: [String: Int?] = ["speedPercent": speedPercent, "semitones": semitones, "cents": cents]
        var fields: [String: Any] = ["original": original]
        fields.merge(settings.compactMapValues { $0 }) { _, new in new }
        return await typed("recording.sound.set", facadeRequest(fields))
    }

    /// The call `name` on this piece and its typed answer, read on the core's thread. Every typed call above takes the
    /// caller's isolation to here and on to `MusicCore.run`, so it is queued as it is issued and keeps its order with the
    /// caller's other calls (the note editor's begin, then an edit, then Save).
    private func typed<Value: Decodable & Sendable>(_ name: String, _ request: String?, isolation: isolated (any Actor)? = #isolation) async -> Answer<Value> {
        let piece = piece
        return await MusicCore.run { Answer<Value>(MusicCore.call(piece: piece, name, request), of: name) }
    }
}
