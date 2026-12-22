import CoreGraphics
import XCTest

@testable import MotiffLab

/// The facade's answers as data (audit C3, step B5): tests/contracts/facade-answers/*.json, which music-core's
/// FacadeAnswersContractTests writes and keeps equal to what the facade answers on the example piece, decode into the app's
/// typed answers (PieceAnswers.swift) through `FacadeAnswer.decode`, as `PieceCore` decodes them, and from those into what
/// the features read. A field renamed or retyped in C# changes the file there, and fails the decode here on the field the
/// app needs. The files are read where they lie in the repository (`#filePath`).
final class FacadeAnswerFixturesTests: XCTestCase {
    private var reported: [String] = []

    override func setUp() {
        FacadeAnswer.broken = { [weak self] in self?.reported.append($0) }
    }

    override func tearDown() {
        FacadeAnswer.broken = FacadeAnswer.loud
    }

    func testTheSelectionsDecode() throws {
        let answers = try Self.answers("select")
        XCTAssertEqual(answers.count, 2)
        for (request, text) in answers {
            let selection = try XCTUnwrap(FacadeAnswer.decode(SelectionAnswer.self, text, of: "select")?.selection.map(ScoreSelection.init), "\(reported)")
            let bars = try XCTUnwrap(request?["bars"] as? [String: Int])
            XCTAssertEqual(selection.firstBar, bars["first"])
            XCTAssertEqual(selection.lastBar, bars["last"])
            XCTAssertLessThan(selection.onset, selection.end)
            XCTAssertNotNil(selection.firstBeat)
            XCTAssertNotNil(selection.lastBeat)
            XCTAssertFalse(selection.noteIds.isEmpty)
            XCTAssertEqual(selection.hand, (request?["filter"] as? [String: String])?["hand"], "the filter names the hand only when narrowed")
        }
        XCTAssertEqual(reported, [])
    }

    func testThePlaybackScoreDecodes() throws {
        let (_, text) = try XCTUnwrap(Self.answers("playback").first)
        let answer = try XCTUnwrap(FacadeAnswer.decode(PlaybackAnswer.self, text, of: "playback"), "\(reported)")
        let kept = try XCTUnwrap(facadeObject(text))
        let score = PlaybackScore(answer)
        XCTAssertEqual(score.notes.count, (kept["notes"] as? [Any])?.count)
        XCTAssertEqual(score.timeline.tempos.count, (kept["tempos"] as? [Any])?.count)
        XCTAssertEqual(score.timeline.bars.count, (kept["bars"] as? [Any])?.count)
        XCTAssertEqual(score.barNumbers.count, score.timeline.bars.count)
        XCTAssertEqual(score.barBeats.marks.count, (kept["beats"] as? [Any])?.count, "every beat tells its bar and beat")
        XCTAssertTrue(score.hands.canSeparate, "the example's notes carry both hands")
        let tempo = try XCTUnwrap(score.tempo, "the tempo shown is read")
        XCTAssertEqual(tempo.source, "notated")
        XCTAssertEqual(reported, [])
    }

    /// The chosen place's rhythm (2.0 stage 3): the count for the notes' page, the two hands for the roll's, and how the
    /// place is made for its panel; the rhythm alone decodes as any playback score, each hand on one pitch.
    func testThePlacesRhythmDecodes() throws {
        let playback = try XCTUnwrap(Self.answers("rhythm", call: "playback").first).text
        let alone = PlaybackScore(try XCTUnwrap(FacadeAnswer.decode(PlaybackAnswer.self, playback, of: "playback"), "\(reported)"))
        XCTAssertEqual(Set(alone.notes.map(\.pitch)).count, 2, "the right hand's sound and the left's")

        let counted = try XCTUnwrap(Self.answers("rhythm", call: "rhythm.count").first).text
        let count = try XCTUnwrap(FacadeAnswer.decode(RhythmCountAnswer.self, counted, of: "rhythm.count"), "\(reported)")
        XCTAssertEqual(count.marks.first?.text, "1")
        XCTAssertEqual(count.marks.first?.kind, "beat")
        XCTAssertEqual((count.argument["marks"] as? [[String: Any]])?.count, count.marks.count)
        XCTAssertEqual(count.marks.map(\.at), count.marks.map(\.at).sorted())

        let lanes = try XCTUnwrap(Self.answers("rhythm", call: "rhythm.hands").first).text
        let hands = try XCTUnwrap(FacadeAnswer.decode(RhythmHandsAnswer.self, lanes, of: "rhythm.hands"), "\(reported)")
        XCTAssertEqual(hands.bars.map(\.number), [1, 2, 3, 4])
        XCTAssertFalse(hands.right.isEmpty)
        XCTAssertFalse(hands.left.isEmpty)
        XCTAssertEqual(Set(hands.argument.keys), ["bars", "beats", "right", "left", "together"], "what the roll's page reads")

        let made = try XCTUnwrap(Self.answers("rhythm", call: "rhythm.place").first).text
        let place = try XCTUnwrap(FacadeAnswer.decode(RhythmPlaceAnswer.self, made, of: "rhythm.place"), "\(reported)")
        XCTAssertFalse(place.isEmpty)
        XCTAssertNotNil(place.patterns.first?.figure)
        XCTAssertNotNil(place.patterns.first?.spoken)
        XCTAssertEqual(reported, [])
    }

    /// The metronome's click pattern (brief 4.4.8): the places over the piece's bars for the engine, one for one, and a
    /// bar of it for the metronome's own clock, as many places as its beats have parts.
    func testTheClickPatternDecodes() throws {
        let answers = try Self.answers("clicks")
        let clicks = try XCTUnwrap(FacadeAnswer.decode(ClicksAnswer.self, try XCTUnwrap(answers.first).1, of: "playback.clicks"), "\(reported)")
        let track = ClickTrack(clicks)
        XCTAssertFalse(track.at.isEmpty)
        XCTAssertEqual(track.at.count, clicks.at.count, "a level and a bar's start for every place")
        XCTAssertEqual(track.at, track.at.sorted(), "in time order, as the engine reads them")
        XCTAssertTrue(track.starts.contains(true))
        XCTAssertEqual(track.cycle, [true, true, false])
        XCTAssertTrue(track.levels.allSatisfy { ClickLevel(rawValue: $0) != nil }, "every level is one the click knows")

        let (request, text) = try XCTUnwrap(answers.last)
        let bar = ClickBar(try XCTUnwrap(FacadeAnswer.decode(ClickBarAnswer.self, text, of: "metronome.clicks"), "\(reported)"))
        XCTAssertEqual(bar.parts, 2)
        XCTAssertEqual(bar.levels.count, try XCTUnwrap(request?["beats"] as? Int) * bar.parts)
        XCTAssertEqual(bar.levels.first, ClickLevel.first.rawValue)
        XCTAssertEqual(bar.cycle, track.cycle)
        XCTAssertEqual(reported, [])
    }

    /// The roll's payload (step B7): typed, it reaches the page (`RollAnswer.argument`, RollPage.load) with every field and
    /// value music-core wrote, as the answer was passed on before it was typed.
    func testTheRollsPayloadDecodesAndReachesThePageAsItWas() throws {
        let (_, text) = try XCTUnwrap(Self.answers("roll").first)
        let roll = try XCTUnwrap(FacadeAnswer.decode(RollAnswer.self, text, of: "roll"), "\(reported)")
        XCTAssertEqual(reported, [])
        XCTAssertEqual(roll.notes.count, roll.ids.count * 7, "seven numbers a note")
        XCTAssertEqual(roll.bars.count % 4, 0, "four numbers a bar")
        XCTAssertEqual(roll.names.notes.count, roll.ids.count)
        XCTAssertEqual(roll.names.short.count, roll.ids.count)
        XCTAssertEqual(roll.names.rows.count, roll.names.keyTicks.count, "a row of names for each key signature")
        XCTAssertTrue((roll.names.rows + roll.names.shortRows).allSatisfy { $0.count == 128 }, "one name for each MIDI pitch")
        XCTAssertEqual(roll.names.octaves.count, 11)
        XCTAssertEqual(facadeRequest(roll.argument), facadeRequest(try XCTUnwrap(facadeObject(text))), "what the page gets is the answer")
    }

    func testTheCorrectionsDecode() throws {
        let answers = try Self.answers("corrections")
        XCTAssertEqual(answers.count, 18, "each call's answer but the version's two, which only build the state")
        let read = try answers.map { try XCTUnwrap(FacadeAnswer.decode(CorrectionsAnswer.self, $0.text, of: "corrections"), "\(reported)") }
        XCTAssertEqual(reported, [])
        let bars = read.map(NoteCorrections.init)
        XCTAssertTrue(read.allSatisfy { EditsLayerState($0.edits) == EditsLayerState(count: $0.edits.count) }, "opened strictly: no layer, on")

        let none = bars[0]
        XCTAssertEqual(none.bar, 2)
        XCTAssertEqual(none.count, 0)
        XCTAssertEqual(none.notes.count, 7)
        XCTAssertTrue(none.removed.isEmpty)
        XCTAssertNil(none.notes[0].place.offset, "on the beat")
        XCTAssertEqual(none.notes[2].place.offset, "1 sixteenth")
        XCTAssertTrue(none.notes[1].canShorter)
        XCTAssertFalse(read[0].canUndo)

        XCTAssertEqual(bars[1].notes.first { $0.id == "n_0010" }?.edited, true)
        XCTAssertEqual(bars[1].count, 1)
        XCTAssertEqual(bars[2].removed.map(\.id), ["n_0013"])
        XCTAssertNotNil(bars[2].removed.first?.place.offset)
        XCTAssertEqual(bars[3].count, 1, "the removal undone")
        XCTAssertEqual(bars[4].count, 0, "put back as imported")

        // The note editor's draft: begun, a note added (the only answer with "added") and set, Cancel, then Save.
        XCTAssertEqual(answers[5].request?["bar"] as? Int, 2)
        XCTAssertFalse(read[5].canUndo || read[5].changed)
        XCTAssertEqual(read.compactMap(\.added), ["a1"])
        XCTAssertEqual(read[6].added, "a1")
        XCTAssertTrue(read[6].canUndo && read[6].changed)
        XCTAssertEqual(read[11].edits.count, 0, "Cancel leaves no edit")
        XCTAssertFalse(read[11].changed)
        XCTAssertEqual(read[14].edits.count, 1, "Save keeps the note taken out")

        // The assistant's draft accepted, then undone whole.
        XCTAssertEqual(bars[15].count, 2)
        XCTAssertEqual(bars[16].count, 1)

        // A bar taken from a version: its notes taken are not corrected here.
        let taken = try XCTUnwrap(bars.last).notes.filter(\.taken)
        XCTAssertEqual(taken.count, 3)
        XCTAssertTrue(taken.allSatisfy { !$0.canEarlier && !$0.canShorter && $0.id.hasPrefix("perf-") })
    }

    func testTheCorrectionsLayerDecodes() throws {
        let answers = try Self.answers("corrections.layer")
        XCTAssertEqual(answers.count, 6)
        let read = try answers.map { try XCTUnwrap(FacadeAnswer.decode(CorrectionsAnswer.self, $0.text, of: "corrections"), "\(reported)") }
        XCTAssertEqual(reported, [])
        let layers = read.map { EditsLayerState($0.edits) }

        let laid = layers[0]
        XCTAssertTrue(laid.on)
        XCTAssertEqual(laid.count, 6)
        XCTAssertEqual(laid.moved, [EditsLayerState.Moved(noteId: "n_9998", to: "n_0014", bar: 2)])
        XCTAssertEqual(laid.unfit.map(\.reason), ["missing", "changed", "idTaken"])
        XCTAssertEqual(laid.unfitNotes.map(\.id), ["n_9999", "n_0012", "n_0015"])
        XCTAssertEqual(NoteCorrections(read[0]).notes.filter(\.edited).map(\.id), ["n_0010", "n_0014"])
        XCTAssertEqual(NoteCorrections(read[0]).removed.map(\.id), ["n_0013"])

        XCTAssertEqual(layers[1].unfitNotes.map(\.id), ["n_0012", "n_0015"], "the correction dropped leaves the log")
        XCTAssertEqual(layers[1].count, 5)
        XCTAssertFalse(layers[2].on)
        XCTAssertEqual(layers[2].count, 5, "the corrections are kept while off")
        XCTAssertTrue(NoteCorrections(read[3]).notes.allSatisfy { !$0.edited }, "off: the notes as recognised")
        XCTAssertTrue(layers[4].on)
        XCTAssertTrue(layers[5].moved.isEmpty, "the correction laid on a near note put back")
    }

    func testTheSourceLayersOfAPdfDecode() throws {
        let (_, text) = try XCTUnwrap(Self.answers("sources.layers.pdf", of: "Nocturne.pdf").first)
        let layers = try XCTUnwrap(SourceLayers(answer: text), "\(reported)")
        XCTAssertEqual(reported, [])
        XCTAssertNil(layers.working, "a piece that is only its PDF has no working notes")
        XCTAssertEqual(layers.original("src_pdf")?.pageMarks, 1, "its bookmark")
    }

    /// The musician's own phrases (contract 18, decision record 0043): none in a piece just opened; then each edit's
    /// phrases with their bar and beat, parts and names, the state the project keeps with the one before it (a step of
    /// Undo), the place stopped at, the sections' letters over them, and the neighbour a shelf arrow goes to.
    func testTheOwnPhrasesDecode() throws {
        let answers = try Self.answers("phrases.marks")
        XCTAssertEqual(answers.count, 10)
        let read = try answers.filter { $0.request?["cursor"] == nil }.map { try XCTUnwrap(PiecePhrases(answer: $0.text), "\(reported)") }
        XCTAssertEqual(reported, [])

        XCTAssertEqual(read[0].units, [], "nothing finds phrases")
        XCTAssertEqual(read[0].sections, [])
        XCTAssertEqual(read[0].state, PhraseState(ends: [], cuts: [], names: [], partNames: [], remembered: nil))
        XCTAssertNil(read[0].previous, "no edit")

        let first = try XCTUnwrap(read[1].unit(1), "a boundary set: the phrase from the piece's start to it")
        XCTAssertEqual([first.onset, first.end], [0, 2880])
        XCTAssertEqual([first.startBar, first.startBeat], [0, 3], "the upbeat")
        XCTAssertEqual(first.name, "")
        XCTAssertEqual(read[1].previous, read[0].state, "the state before the edit: its Undo")
        XCTAssertEqual(read[1].state.ends, [2880], "the state it left: Undo's expected")

        XCTAssertEqual(read[2].units.map(\.number), [1, 2])
        XCTAssertEqual(read[2].sections.map(\.label), ["A", "A′"], "the form over the musician's phrases")
        XCTAssertEqual(read[2].sections.first?.sharesWith, ["section_2"])
        XCTAssertEqual([read[2].sections[1].selectableOnset, read[2].sections[1].selectableEnd], [2880, 5760], "a tap selects all of it")

        let divided = try XCTUnwrap(read[3].unit(2))
        XCTAssertEqual(divided.parts.map(\.letter), ["a", "b"], "«2a», «2b»")
        XCTAssertEqual(divided.parts.map { [$0.onset, $0.end] }, [[2880, 4320], [4320, 5760]])
        XCTAssertEqual(read[3].state.cuts, [4320])
        XCTAssertEqual(read[4].unit(2)?.name, "Ответ")
        XCTAssertEqual(read[4].state.names, [PhraseState.Name(at: 2880, name: "Ответ")], "a name is kept by where its phrase starts")
        XCTAssertEqual(read[5].unit(2)?.parts.map(\.name), ["", "повтор"])

        XCTAssertEqual(read[6].units.map(\.end), [2520, 5760], "a boundary moved to the note nearest")
        XCTAssertEqual(read[6].unit(2)?.name, "Ответ", "its name went with it")
        XCTAssertEqual(read[6].previous?.ends, [2880, 5760])

        XCTAssertEqual(read[7].remembered, PhrasesAnswer.Remembered(onset: 4320, end: 5760, phrase: 2, part: 1), "«Продолжить с фразы 2b»")
        XCTAssertEqual(read[7].state.remembered, 4320)
        XCTAssertEqual(read[8].unit(2)?.parts, [], "the part's boundary removed")
        XCTAssertEqual(read[8].remembered, PhrasesAnswer.Remembered(onset: 2520, end: 5760, phrase: 2, part: nil), "the phrase that holds it now")

        let asked = try XCTUnwrap(Self.answers("phrases.marks", call: "phrases.neighbour").first)
        let neighbour = try XCTUnwrap(FacadeAnswer.decode(PhraseNeighbourAnswer.self, asked.text, of: "phrases.neighbour"), "\(reported)")
        XCTAssertEqual(neighbour.place, SpanAnswer(onset: 2520, end: 4320), "from part b back to part a")
    }

    /// The приёмы of a variant heard from a recording (c-4b): an inserted bar, with no base to hear and no draft bars yet,
    /// and a simplification, each with the stretch of the recording it was heard from.
    @MainActor
    func testTheTechniquesHeardFromARecordingDecode() throws {
        let (_, text) = try XCTUnwrap(Self.answers("drafts.techniques.heard").first)
        let read = try XCTUnwrap(FacadeAnswer.decode(DraftTechniquesAnswer.self, text, of: "drafts.techniques"), "\(reported)")
        let model = DraftTechniquesModel()
        model.keep([read])
        let spots = model.spots
        XCTAssertEqual(spots.count, 2)
        XCTAssertEqual(spots.map { $0.occurrence.recording?.original }, ["src_rec", "src_rec"])
        XCTAssertEqual(spots.map { $0.occurrence.recording?.from }, [31500, 36000])
        XCTAssertTrue(spots[0].heard(variant: false).span.isEmpty, "an inserted bar: «Как в нотах» has nothing to play")
        XCTAssertEqual(spots[0].heard(variant: true).span, 0..<1440, "but the variant has its bar")
        XCTAssertFalse(spots[0].offer.hands, "no hand over a bar not yet put in")
        XCTAssertEqual(spots[1].heard(variant: false).variant, "v_0001", "the base, opened alone")
        XCTAssertEqual(spots[1].heard(variant: false).span, 2160..<2880)
        XCTAssertEqual(spots[1].heard(variant: true).span, 4320..<5040, "the variant's own ticks")
        XCTAssertEqual(DraftTechniquesModel.status(spots[0], UIText(language: "en")), "not sure · 0 of 14 notes in place")
        XCTAssertEqual(reported, [])
    }

    /// The seams' calls carry each draft's tally in the Sources they answer (c-4b over c-5), read as any Sources answer.
    func testTheSeamsSourcesCarryTheTally() throws {
        let answers = try Self.answers("drafts.seams")
        XCTAssertEqual(answers.count, 9, "each call's answer")
        let layers = try [0, 1, 3, 4, 6, 8].map { try XCTUnwrap(SourceLayers(answer: answers[$0].text), "answer \($0): \(reported)") }
        XCTAssertEqual(layers.map { $0.drafts.first?.techniques }, [0, 0, 0, 0, 0, 0], "two places, no variant: no приём")
        XCTAssertEqual(reported, [])
    }

    /// The collage (v1.2, the plan's answer 5, c-6): another piece's drafts with its summary, as the «В черновик» sheet lists
    /// them, and a fragment added there, with that piece's project file to save in place of the one sent.
    @MainActor
    func testTheCollageDecodes() throws {
        let answers = try Self.answers("drafts.collage")
        let drafts = try XCTUnwrap(FacadeAnswer.decode(PieceDraftsAnswer.self, answers[0].text, of: "project.drafts"), "\(reported)")
        XCTAssertEqual(drafts.drafts.map { SourceLayers.Draft($0) }, [SourceLayers.Draft(id: "d_0001", name: "Ode", caption: "from the file's notes", places: 1, shelf: 0)])
        XCTAssertEqual(PieceSummary(answer: answers[0].text)?.shownTitle(else: "Ode"), "Ode to Joy, theme", "the score names it")
        let added = try XCTUnwrap(FacadeAnswer.decode(DraftAddedElsewhereAnswer.self, answers[1].text, of: "drafts.add"), "\(reported)")
        XCTAssertEqual(added.draft, "d_0001")
        XCTAssertTrue(added.file.contains("\"pl_0002\""), "the project file with the new place")
        XCTAssertEqual(reported, [])
    }

    /// The register at a seam (v1.2, the plan's answer 3): the second place two octaves up, so the seam tells of the
    /// register alone, in music-core's words («② an octave higher»), with the octave down as its offer; its diamond shows.
    @MainActor
    func testTheRegisterAtASeamDecodes() throws {
        let answers = try Self.answers("drafts.register")
        let read = try XCTUnwrap(FacadeAnswer.decode(DraftSeamsAnswer.self, answers[3].text, of: "drafts.seams"), "\(reported)")
        let english = UIText(language: "en")
        let model = DraftSeamsModel()
        model.keep(read.seams)
        let seam = try XCTUnwrap(model.shown.first, "the register alone shows a diamond")
        XCTAssertEqual(seam.changes, ["register"])
        XCTAssertEqual(seam.register, DraftSeamsAnswer.Register(direction: "higher", label: "② an octave higher"))
        XCTAssertEqual(seam.offers.map(\.label), ["② an octave lower"])
        XCTAssertEqual(seam.offers.map(\.semitones), [-12], "one step of an octave")
        XCTAssertNil(seam.bridge, "the same key: no bridge")
        XCTAssertEqual(model.markers(english).first?["label"] as? String, "Seam of bars 4 and 5: register")
        XCTAssertEqual(DraftSeamsModel.changes(seam, UIText(language: "ru")), "регистр")
        XCTAssertEqual(reported, [])
    }

    /// A bridge where the keys differ (v1.2, the plan's answer 2): the seam offers «Bridge · 3 candidates»; put in, a new
    /// place stands between the two, its three candidates its variants with the chords they sound, the first the base; a
    /// candidate chosen, the place removed and undone, each answered as the sources. A bridge's label opens its card, and a
    /// seam picked puts it away.
    @MainActor
    func testTheBridgeAtASeamDecodes() throws {
        let answers = try Self.answers("drafts.bridge")
        let seams = try XCTUnwrap(FacadeAnswer.decode(DraftSeamsAnswer.self, answers[3].text, of: "drafts.seams"), "\(reported)")
        let seam = try XCTUnwrap(seams.seams.first)
        XCTAssertEqual(seam.changes, ["key"])
        XCTAssertEqual(seam.bridge, DraftSeamsAnswer.Bridge(place: "pl_0002", candidates: 3, label: "Bridge · 3 candidates"))
        XCTAssertNil(seam.register, "the same register: silent")

        let view = try XCTUnwrap(FacadeAnswer.decode(DraftViewAnswer.self, answers[5].text, of: "drafts.open"), "\(reported)")
        XCTAssertEqual(view.draft.places.map(\.bridge), [false, true, false], "the bridge between ① and the place after it")
        let bridge = view.draft.places[1]
        XCTAssertEqual(bridge.label, "② Bridge · 3 variants")
        XCTAssertEqual(bridge.variants.map(\.bridge), ["dominant", "commonChord", "bassWalk"])
        XCTAssertEqual(bridge.variants.map(\.base), [true, false, false], "the first candidate the base")
        XCTAssertEqual(bridge.variants.first?.explanation, "F♯7 (V7) in B minor")
        XCTAssertNil(view.draft.places[0].variants.first?.bridge, "a place of notes has no candidates")

        let steps = try [4, 6, 7, 8].map { try XCTUnwrap(SourceLayers(answer: answers[$0].text), "answer \($0): \(reported)") }
        XCTAssertEqual(steps.map { $0.drafts.first?.places }, [3, 3, 2, 3], "put in, chosen, removed, undone")

        let model = DraftSeamsModel()
        model.keep(seams.seams)
        model.pickLabel(bridge.id, at: CGPoint(x: 10, y: 20))
        XCTAssertEqual(model.label?.place, "pl_0003")
        XCTAssertNotNil(model.pick(DraftSeamsModel.key(seam), at: nil))
        XCTAssertNil(model.label, "one card at a time")
        model.pickLabel(bridge.id, at: .zero)
        XCTAssertNil(model.picked)
        model.close()
        XCTAssertNil(model.label)
        XCTAssertEqual(reported, [])
    }

    /// A draft's map (v1.1 step 7): `drafts.open` lists each place's variants, the base marked, and the shelf; a variant put
    /// from the shelf into a place and as a new place, a new base, which drops the place's step, each answered as the
    /// sources, and `drafts.undo` taking back the new base (a change of structure) and then the step it dropped.
    @MainActor
    func testTheDraftMapDecodes() throws {
        let answers = try Self.answers("drafts.map")
        XCTAssertEqual(answers.count, 12, "each call's answer")
        let before = try XCTUnwrap(FacadeAnswer.decode(DraftViewAnswer.self, answers[4].text, of: "drafts.open"), "\(reported)")
        XCTAssertEqual(before.draft.places.map { $0.variants.map(\.base) }, [[true], [true]])
        XCTAssertEqual(before.draft.shelf.map(\.label), ["Notes 1–4 · right hand", "Notes 5–8 · left hand"])
        let after = try XCTUnwrap(FacadeAnswer.decode(DraftViewAnswer.self, answers[9].text, of: "drafts.open"), "\(reported)")
        XCTAssertEqual(after.draft.places.count, 3, "the left hand as a new place")
        XCTAssertEqual(after.draft.places[0].variants.map(\.id), ["v_0001", "v_0003"])
        XCTAssertEqual(after.draft.places[0].variants.first { $0.base }?.label, "Notes 1–4 · right hand", "the new base")
        XCTAssertTrue(after.draft.shelf.isEmpty)

        let steps = try [5, 6, 8, 10, 11].map { try XCTUnwrap(SourceLayers(answer: answers[$0].text), "answer \($0): \(reported)") }
        XCTAssertEqual(steps.map { $0.drafts.first?.shelf }, [1, 0, 0, 0, 0])
        XCTAssertEqual(steps.map { $0.drafts.first?.places }, [2, 3, 3, 3, 3])
        XCTAssertEqual(reported, [])
    }

    /// A recording's saved segments, marks and sound (v2.0, decision record 0042, project file 24): every `recording.*`
    /// call answers the recording's whole state, a removal also the segment removed, which is put back as it was.
    func testTheRecordingsSegmentsAndSoundDecode() throws {
        let answers = Array(try Self.answers("recording").dropFirst())
        XCTAssertEqual(answers.count, 9, "each recording call's answer, after the recording added")
        let calls = ["recording.segments", "recording.segment.add", "recording.segment.add", "recording.segment.change", "recording.segment.remove",
                     "recording.segment.add", "recording.sound.set", "recording.sound.reset", "recording.sound.reset"]
        let states = try zip(answers, calls).map { try XCTUnwrap(FacadeAnswer.decode(RecordingWorkAnswer.self, $0.text, of: $1), "\($1): \(reported)") }
        XCTAssertEqual(reported, [])

        XCTAssertEqual(states[0].original, "src_rec")
        XCTAssertEqual(states[0].durationMs, 161_000)
        XCTAssertTrue(states[0].segments.isEmpty)
        XCTAssertTrue(states[0].sound.asRecorded)
        XCTAssertEqual(states[0].limits, .init(minSpeedPercent: 25, maxSpeedPercent: 150, maxPauseMs: 3000, maxSemitones: 12, maxCents: 50))
        XCTAssertEqual(states[2].segments.map(\.id), ["sg_0002", "sg_0001"], "in time order, not in the order made")
        XCTAssertEqual(states[2].segments.map(\.isMark), [true, false])
        XCTAssertNil(states[2].segments[0].name)
        XCTAssertEqual(states[3].segments[0], .init(id: "sg_0002", name: "Entry", startMs: 12_000, endMs: 20_000, createdAt: "2026-12-16T09:02:00.0000000+00:00"))
        let removed = try XCTUnwrap(states[4].removed)
        XCTAssertEqual(removed.id, "sg_0001")
        XCTAssertEqual(states[4].segments.map(\.id), ["sg_0002"])
        XCTAssertNil(states[5].removed, "only a removal answers the segment removed")
        XCTAssertEqual(states[5].segments, states[3].segments, "put back as it was")
        let restore = try XCTUnwrap(answers[5].request?["restore"] as? [String: Any])
        XCTAssertEqual(restore["id"] as? String, removed.id)
        XCTAssertEqual(restore["createdAt"] as? String, removed.createdAt, "sent back as it was answered")
        XCTAssertEqual(states[6].sound, .init(speedPercent: 70, pauseMs: 2000, semitones: -2, cents: 15, asRecorded: false))
        XCTAssertEqual(states[7].sound, .init(speedPercent: 70, pauseMs: 2000, semitones: 0, cents: 0, asRecorded: false), "the pitch alone reset")
        XCTAssertTrue(states[8].sound.asRecorded)
    }

    /// A version with bars taken into the notes, as a file saved before v1.1 holds it (the bar-by-bar merge left the
    /// iPad, ADR 0034 section 8): the answers of a bar taken and restored, read as any version is.
    func testAVersionWithTakenBarsDecodes() throws {
        let answers = try Self.answers("performance.taken")
        XCTAssertEqual(answers.count, 2, "each call's answer but the version added")
        let applied = try [(0, "performance.takeAll"), (1, "performance.restore")].map {
            try XCTUnwrap(FacadeAnswer.decode(PerformanceAnswer.self, answers[$0.0].text, of: $0.1), "\(reported)")
        }
        XCTAssertEqual(reported, [])

        var shelf = VersionShelf()
        XCTAssertTrue(shelf.read(performance: applied[0]))
        XCTAssertEqual(shelf.shownId, "perf_1")
        XCTAssertEqual(shelf.taken.map(\.bar), [5], "the bar taken, drawn as a taken-bar line")
        XCTAssertEqual(shelf.matched, shelf.printed)
        let bar5 = try XCTUnwrap(shelf.bars.first { $0.bar == 5 })
        XCTAssertTrue(bar5.taken && bar5.differs)
        XCTAssertEqual(bar5.played, 3)
        XCTAssertNotNil(bar5.span)
        XCTAssertTrue(shelf.read(performance: applied[1]))
        XCTAssertEqual(shelf.taken.count, 0, "restored, no bar is taken")
        XCTAssertEqual(shelf.entries.count, 1)
    }

    /// Each answer a file keeps, with its request, as the facade's text; a call that only builds the state keeps none.
    /// `fixture`: the file the piece is made from, as the file names it.
    /// The answers kept in `name`.json, of the call `call` alone when given.
    static func answers(_ name: String, of fixture: String = "FurElise.musicxml", call: String? = nil) throws -> [(request: [String: Any]?, text: String)] {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("contracts/facade-answers/\(name).json")
        let file = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any], url.path)
        XCTAssertEqual(file["fixture"] as? String, fixture)
        let entries = try XCTUnwrap(file["answers"] as? [[String: Any]])
        return try entries.compactMap { entry -> (request: [String: Any]?, text: String)? in
            guard let answer = entry["answer"] as? [String: Any], call == nil || entry["call"] as? String == call else { return nil }
            let text = String(decoding: try JSONSerialization.data(withJSONObject: answer), as: UTF8.self)
            return (entry["request"] as? [String: Any], text)
        }
    }
}
