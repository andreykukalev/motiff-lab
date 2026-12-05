import XCTest

@testable import MotiffLab

/// A recording's notes written by the piece's Notes, as 1.8 built them (docs/ux-baseline.md, REC-01 to REC-05; the plan
/// of 1.8 Andrei said «да» to on 2026-12-01 17:45 UTC, decision record 0037, the lead's decisions in
/// docs/ui-edge-cases.md E-frame-1 to E-frame-10): «Опора ▾» and «Размер, темп, затакт» in «Распознать», the recording
/// heard on the bars of the Notes or told why not, the recording notes' part of «Вид» (ⓘ's until 1.11), the grey
/// overtones and the frame's seams in «Проверить». Für Elise as the app bundles it, in Russian, with a recording added
/// in Sources and heard as the scan server answers: Transkun's notes of a performance of that print (music-core's
/// fixture `transkun-fur-elise-played.mid`, public domain, with a free arpeggio before the pickup and a repeat skipped)
/// or four quarter notes that match nothing (VIEW-09's). Taken through the Sources sheet's controller and the calls
/// «Распознать» and «Вид» make, over the real music-core; the sheet's and the popover's look, and the scan server, are
/// the device's.
@MainActor
final class RecordingFrameBaselineTests: XCTestCase {
    private var pieces: [Int32] = []
    /// What a test left on the device: the project file, the picked sound and the sounds kept beside the project.
    private var leftovers: [URL] = []

    override func tearDown() async throws {
        for piece in pieces { MusicCore.close(piece: piece) }
        pieces = []
        for url in leftovers { try? FileManager.default.removeItem(at: url) }
        leftovers = []
    }

    private func scratch(_ name: String) -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("rec-baseline-\(UUID().uuidString)-\(name)")
        leftovers.append(url)
        return url
    }

    /// Für Elise opened as the library opens it, saved to a project file of its own, with a recording added in Sources
    /// («Добавить ещё» → a recording, VIEW-07): only its bytes are kept, nothing is heard here.
    private func pieceWithRecording() async throws -> (sources: SourcesController, recording: SourceLayers.Original, notes: String) {
        let example = try XCTUnwrap(OpenPiece.example, "Für Elise is in the app")
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "ru", title: example.title).get()
        pieces.append(piece.id)
        let sources = SourcesController()
        await sources.load(piece: piece.id, file: scratch("piece.motiff.json"))
        let project = try XCTUnwrap(sources.projectId, "music-core says the project's id")
        leftovers.append(OriginalSounds.folder(project: project))
        let take = scratch("take.wav")
        try Data([0, 1, 2, 3, 4, 5, 6, 7]).write(to: take)
        await sources.addRecording(take)
        let recording = try XCTUnwrap(sources.layers.originals.first { $0.isRecording && !$0.isRemoved }, "the recording is an original")
        return (sources, recording, try XCTUnwrap(sources.layers.working, "the piece's own Notes are working"))
    }

    /// Transkun's notes of the performance of Für Elise, as the scan server answers them.
    private func performance() throws -> Data {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "transkun-fur-elise-played", withExtension: "mid"), "bundled with the tests")
        return try Data(contentsOf: url)
    }

    /// Send in «Распознать» once the scan server has heard the recording as `midi`, with what the player chose (`choice`):
    /// the panel's one path (`keepRecognised`), so the toast is the one the player reads. Answers the new Notes' id.
    private func hear(_ midi: Data, _ recording: SourceLayers.Original, in sources: SourcesController, choice: FrameChoice) async throws -> String {
        let heard = HeardRecording(engine: "transkun", milliseconds: 200_000, parts: [(index: 0, midi: midi)])
        let fields = SourcesController.hearFields(heard, original: recording.id, hint: nil, now: "2026-12-02T10:00:00Z", frame: choice)
        let kept = await sources.keepRecognised(.sourcesNotesHear, SourcesController.Recognised(fields: fields, dropped: nil, toast: sources.text["sources.sheet.toastHeard"]))
        XCTAssertNil(kept, "music-core keeps the notes heard")
        return try XCTUnwrap(sources.fresh, "new Notes under the recording")
    }

    /// The performance heard with «Опора» on the piece's Notes and a tempo entered, then made the working notes, as «Вид»
    /// shows them: what the `frame` call answers for them.
    private func heardOnTheNotes() async throws -> (sources: SourcesController, notes: String, heard: String, frame: RecordingFrameAnswer) {
        let (sources, recording, notes) = try await pieceWithRecording()
        let choice = FrameChoice(reference: notes, entered: FrameEntry(quarterNotesPerMinute: 66))
        let heard = try await hear(try performance(), recording, in: sources, choice: choice)
        await sources.makeWorking(try XCTUnwrap(sources.layers.notes(heard)))
        _ = await sources.refresh()
        XCTAssertEqual(sources.layers.working, heard, "the notes heard are the working notes")
        return (sources, notes, heard, try await frameAnswer(of: sources))
    }

    private func frameAnswer(of sources: SourcesController) async throws -> RecordingFrameAnswer {
        let answer = await PieceCore(piece: sources.piece).frame()
        return try XCTUnwrap(answer.value, answer.text)
    }

    /// The bars «Проверить» lists, as music-core answers `check` for the working notes.
    private func check(_ sources: SourcesController) async throws -> CheckShelf {
        let piece = sources.piece
        let answer = await MusicCore.run { PieceCore(piece: piece).send(.check) }
        return try XCTUnwrap(CheckShelf(answer: answer))
    }

    /// REC-01: «Распознать» on a recording of a piece with Notes offers «Опора ▾» over the Notes music-core offers, the
    /// working ones first and «Без опоры» last, first set to the working Notes (E-frame-1) and only on the first read, so a
    /// pick, «Без опоры» too, stays (E-frame-9); «Размер, темп, затакт» are optional: the metres are music-core's, the pickup
    /// stops a 16th short of the bar, an empty or 0 tempo is not entered, and nothing entered sends nothing.
    func testREC01RecogniseOffersTheReferenceAndTheOptionalMetreTempoAndPickup() async throws {
        let (sources, recording, notes) = try await pieceWithRecording()
        XCTAssertTrue(sources.canRecognise(recording), "«Распознать» on the recording's row")
        let offer = try await frameAnswer(of: sources)
        XCTAssertNil(offer.frame, "nothing heard yet")
        XCTAssertEqual(offer.offered.map(\.id), [notes], "the piece's own Notes")
        XCTAssertEqual(FrameChoice.kept(nil, first: true, offered: offer.offered), notes, "«Опора» first the working Notes")
        XCTAssertEqual(FrameReferencePicker.choices(offer.offered, offersNone: true), [notes, nil], "«Без опоры» last")
        XCTAssertNil(FrameChoice.kept(nil, first: false, offered: offer.offered), "E-frame-9: «Без опоры» picked stays")
        XCTAssertEqual(FrameChoice.kept(notes, first: false, offered: offer.offered), notes)
        XCTAssertNil(FrameChoice.standard([]), "E-frame-1: «Без опоры» only on a piece with no Notes to offer")

        XCTAssertEqual(offer.signatures.first { $0.signature == "3/8" }?.sixteenths, 6, "the metres as music-core takes them")
        XCTAssertEqual(FrameEntry(signature: "3/8").longestPickup(in: offer.signatures), 5, "E-frame-3: a 16th short of its bar")
        XCTAssertEqual(FrameEntry().longestPickup(in: offer.signatures), 15, "no metre: a 16th short of the longest bar")
        XCTAssertNil(FrameEntry.tempo(typed: ""), "E-frame-2: empty is not entered")
        XCTAssertNil(FrameEntry.tempo(typed: "0"))
        XCTAssertEqual(FrameEntry.tempo(typed: "66"), 66)
        XCTAssertEqual(Array(FrameChoice(reference: notes).fields.keys), ["reference"], "nothing entered: no \"entered\"")
        XCTAssertEqual(Array(FrameEntry(signature: "3/8", pickup: 0).fields.keys), ["signature"], "E-frame-8: no pickup sent")
        let heard = HeardRecording(engine: "transkun", milliseconds: 1_000, parts: [(index: 0, midi: Data([1]))])
        let sent = SourcesController.hearFields(heard, original: recording.id, hint: nil, now: "", frame: FrameChoice(reference: notes))
        XCTAssertEqual(sent["reference"] as? String, notes, "the reference goes with Send")
        XCTAssertNil(SourcesController.hearFields(heard, original: recording.id, hint: nil, now: "", frame: FrameChoice())["reference"], "«Без опоры»: guessed as before")

        let russian = UIText(language: "ru")
        XCTAssertEqual(russian["frame.reference"], "Опора")
        XCTAssertEqual(russian["frame.referenceNone"], "Без опоры")
        XCTAssertEqual(russian["frame.entered"], "Размер, темп, затакт")
        XCTAssertEqual(russian["frame.notEntered"], "не указан")
    }

    /// REC-02: heard with «Опора», the recording's notes are new Notes under it on the bars of the piece's Notes, with what
    /// was entered kept; a recording that matches too little of them is written by the recording and the toast says why;
    /// «Опора» on Notes removed meanwhile is written by the recording too and said so (E-frame-10), the hearing kept.
    func testREC02HeardOnTheNotesBarsOrToldWhyNot() async throws {
        let (sources, recording, notes) = try await pieceWithRecording()
        let heard = try await hear(try performance(), recording, in: sources, choice: FrameChoice(reference: notes, entered: FrameEntry(quarterNotesPerMinute: 66)))
        XCTAssertEqual(sources.toast?.text, sources.text["sources.sheet.toastHeard"], "applied: nothing to say why not")
        XCTAssertEqual(sources.layers.notes(heard)?.op, "audioRecognition")
        XCTAssertEqual(sources.layers.original(recording.id)?.notes, [heard], "under the recording")
        XCTAssertEqual(sources.layers.working, notes, "the working notes stay")

        let four = try XCTUnwrap(Data(base64Encoded: AddPieceBaselineTests.heardMidi))
        _ = try await hear(four, recording, in: sources, choice: FrameChoice(reference: notes))
        let refused = try XCTUnwrap(sources.toast?.text)
        XCTAssertTrue(refused.hasPrefix(sources.text["sources.sheet.toastHeard"] + " · Совпало "), refused)
        XCTAssertTrue(refused.hasSuffix("ноты записаны по записи"), refused)

        await sources.makeWorking(try XCTUnwrap(sources.layers.notes(heard)))
        _ = await sources.refresh()
        await sources.remove(try XCTUnwrap(sources.layers.notes(notes)))
        _ = try await hear(try performance(), recording, in: sources, choice: FrameChoice(reference: notes))
        XCTAssertEqual(sources.toast?.text, sources.text["sources.sheet.toastHeard"] + " · Ноты, выбранные опорой, убраны из пьесы — ноты записаны по записи")
    }

    /// REC-03: «Вид» on working notes heard on the Notes' bars: «Ноты записи», the line of honesty, «Такты и ритм» by the Notes;
    /// its «Опора» lists no «Без опоры» (switched off is that, E-frame-5); switched off and on again, the notes are written
    /// again with a toast that undoes it, what was entered kept; with the Notes removed the line says «Опора удалена» and
    /// the bars stay, and «Опора» has nothing left to offer (E-frame-10).
    func testREC03TheInfoTellsWhoseBarsTheNotesHaveAndSwitchesThem() async throws {
        let (sources, notes, heard, read) = try await heardOnTheNotes()
        let frame = try XCTUnwrap(read.frame, "notes heard in a recording have their part in «Вид»")
        XCTAssertEqual(frame.id, heard)
        XCTAssertTrue(frame.applied)
        XCTAssertEqual(frame.reference?.id, notes)
        XCTAssertTrue(frame.line?.hasPrefix("Такты, размер и доли выведены из нот «") == true, frame.line ?? "no line")
        XCTAssertEqual(frame.entered?.quarterNotesPerMinute, 66, "what was entered, kept")
        XCTAssertEqual(RecordingFrameInfo.reference(of: frame, offered: read.offered), notes)
        XCTAssertEqual(FrameChoice.standard(read.offered), notes, "E-frame-1: working notes heard, the first Notes offered")
        XCTAssertFalse(FrameReferencePicker.choices(read.offered, offersNone: false).contains(nil), "no «Без опоры» in «Вид»")
        let russian = UIText(language: "ru")
        XCTAssertEqual(russian["frame.title"], "Ноты записи")
        XCTAssertEqual(russian["frame.bars"], "Такты и ритм")
        XCTAssertEqual(russian.format("frame.byNotes", "Henle"), "по нотам «Henle»")
        XCTAssertEqual(russian["frame.byRecording"], "по записи")

        let off = await sources.writeFrame(of: heard, reference: nil, entered: FrameEntry(frame.entered))
        XCTAssertNil(off, sources.status ?? "written by the recording")
        XCTAssertEqual(sources.toast?.text, sources.text["frame.toastByRecording"])
        XCTAssertNotNil(sources.toast?.undo, "the toast undoes it")
        let afterOff = try await frameAnswer(of: sources)
        let byRecording = try XCTUnwrap(afterOff.frame)
        XCTAssertFalse(byRecording.applied)
        XCTAssertNil(byRecording.line)
        XCTAssertEqual(FrameEntry(byRecording.entered), FrameEntry(quarterNotesPerMinute: 66), "what was entered stays")

        let on = await sources.writeFrame(of: heard, reference: notes, entered: FrameEntry(byRecording.entered))
        XCTAssertNil(on, sources.status ?? "written on the Notes again")
        XCTAssertEqual(sources.toast?.text, sources.text.format("frame.toastByNotes", frame.reference?.name ?? ""))
        let afterOn = try await frameAnswer(of: sources)
        XCTAssertEqual(afterOn.frame?.line, frame.line, "the same bars as heard")

        await sources.remove(try XCTUnwrap(sources.layers.notes(notes)))
        let removed = try await frameAnswer(of: sources)
        let kept = try XCTUnwrap(removed.frame)
        XCTAssertTrue(kept.applied, "the bars stay as they were")
        XCTAssertEqual(kept.reference?.removed, true)
        XCTAssertTrue(kept.line?.hasSuffix("Опора удалена: такты остались как были.") == true, kept.line ?? "no line")
        XCTAssertEqual(removed.offered, [], "nothing left to take the bars from")
        XCTAssertNil(FrameChoice.kept(notes, first: false, offered: removed.offered), "E-frame-10: the Notes picked gone")
    }

    /// REC-04: the grey notes are the ones music-core takes for likely overtones: the frame's, counted in «Вид» («Вероятных
    /// призвуков: N (серые)»), are the notation's "artefacts" and reach the page's performance layer, which draws them in the
    /// artefacts' grey; none, no line. This performance has none, so two of its notes are named overtones in its frame as the
    /// project file keeps it (`frameReference.overtones`), as music-core's own test of it does.
    func testREC04TheGreyNotesAreMusicCoresLikelyOvertonesOnThePage() async throws {
        let (sources, _, _, read) = try await heardOnTheNotes()
        XCTAssertNil(try XCTUnwrap(read.frame).overtones, "none counted: no line")
        let piece = sources.piece
        let heard = await MusicCore.run { PieceCore(piece: piece).send(.notation) }
        let mei = try XCTUnwrap(facadeObject(heard)?["mei"] as? String)
        let ids = try NSRegularExpression(pattern: #"<note xml:id="([^"]+)""#).matches(in: mei, range: NSRange(mei.startIndex..., in: mei))
            .prefix(2).compactMap { Range($0.range(at: 1), in: mei).map { String(mei[$0]) } }
        XCTAssertEqual(ids.count, 2)

        let snapshot = await sources.snapshot()
        let saved = try XCTUnwrap(snapshot, "the project file as saved")
        var file = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(saved.utf8)) as? [String: Any])
        var notes = try XCTUnwrap(file["notes"] as? [[String: Any]])
        var kept = try XCTUnwrap(notes[0]["frameReference"] as? [String: Any], "the working notes' frame")
        kept["overtones"] = ids
        notes[0]["frameReference"] = kept
        file["notes"] = notes
        let grey = try await OpenPiece.open(fileName: "piece.motiff.json", data: JSONSerialization.data(withJSONObject: file), language: "ru").get()
        let greyPiece = grey.id
        pieces.append(greyPiece)

        let answer = await PieceCore(piece: greyPiece).frame()
        let counted = try XCTUnwrap(answer.value?.frame, answer.text)
        XCTAssertEqual(counted.artefacts, ids)
        XCTAssertEqual(counted.overtones, "Вероятных призвуков: 2 (серые)", "«Вид» counts them")
        let notation = await MusicCore.run { PieceCore(piece: greyPiece).send(.notation) }
        XCTAssertEqual(Engraving.greyNotes(in: try XCTUnwrap(facadeObject(notation))), ids, "drawn grey: what «Вид» counts")
        let page = SourcesModel.performanceData(markers: [], unheard: [], greyNotes: ids, taken: [])
        XCTAssertEqual(page["artefacts"] as? [String], ids, "to the page's performance layer as its artefacts")
    }

    /// REC-05: where the bars come to the Notes after free playing and where the performance jumps in them, «Проверить» has
    /// a row with the bar, «Шов опоры» and «Переход в нотах»; notes written by the recording have no such rows.
    func testREC05TheFramesSeamsAreRowsOfCheck() async throws {
        let (sources, notes, heard, read) = try await heardOnTheNotes()
        let flags = try await check(sources).flags
        let seam = try XCTUnwrap(flags.first { $0.name == "Шов опоры" }, "the bars come to the Notes after the free arpeggio")
        XCTAssertEqual(seam.text, "Опора: с такта \(seam.bar) такты по нотам")
        let jump = try XCTUnwrap(flags.first { $0.name == "Переход в нотах" }, "the repeat skipped")
        XCTAssertTrue(jump.text.hasPrefix("Переход в нотах: такт "), jump.text)
        XCTAssertNotNil(jump.span, "the row selects its bar")

        let off = await sources.writeFrame(of: heard, reference: nil, entered: FrameEntry(read.frame?.entered))
        XCTAssertNil(off, sources.status ?? "written by the recording")
        let byRecording = try await check(sources).flags
        XCTAssertFalse(byRecording.contains { $0.name == "Шов опоры" || $0.name == "Переход в нотах" }, "no frame, no seams")
        XCTAssertNotNil(sources.layers.notes(notes), "the piece's Notes stay")
    }
}
