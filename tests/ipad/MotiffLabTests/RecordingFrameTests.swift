import XCTest
@testable import MotiffLab

/// A recording's notes written by the piece's Notes on the iPad (v1.8 з-6, decision record 0037): «Опора» and «Размер,
/// темп, затакт» in «Распознать» as sources.notes.hear's fields, the recording notes' ⓘ over music-core's `frame`, the
/// toast of sources.notes.frame and the grey notes from the notation answer.
final class RecordingFrameTests: XCTestCase {
    private func answer(_ json: String) throws -> RecordingFrameAnswer {
        try XCTUnwrap(FacadeAnswer.decode(RecordingFrameAnswer.self, json, of: "frame"))
    }

    private func frame(_ json: String) throws -> RecordingFrameAnswer.Frame? {
        try answer(json).frame
    }

    private let heardFrame = #"""
        {"frame": {"id": "n_2", "applied": true, "reference": {"id": "n_1", "name": "Henle", "removed": false},
         "line": "The bars, metre and beats were inferred from the Notes «Henle», 181 anchors", "overtones": "Likely overtones: 2 (grey)",
         "artefacts": ["e7", "e9"], "refused": null, "entered": {"signature": null, "quarterNotesPerMinute": 66, "pickup": null},
         "offered": [{"id": "n_1", "name": "Henle", "working": true}, {"id": "n_3", "name": "Urtext", "working": false}]},
         "offered": [{"id": "n_1", "name": "Henle", "working": true}, {"id": "n_3", "name": "Urtext", "working": false}],
         "signatures": [{"signature": "2/4", "sixteenths": 8}, {"signature": "3/4", "sixteenths": 12}, {"signature": "4/4", "sixteenths": 16},
                        {"signature": "3/8", "sixteenths": 6}, {"signature": "6/8", "sixteenths": 12}]}
        """#

    func testNothingChosenSendsNoFieldAndTheChoiceSendsWhatTheFacadeTakes() {
        XCTAssertTrue(FrameChoice().fields.isEmpty, "«Без опоры» with nothing entered: the bars guessed as before")
        let choice = FrameChoice(reference: "n_1", entered: FrameEntry(signature: "3/8", quarterNotesPerMinute: nil, pickup: 2))
        XCTAssertEqual(choice.fields["reference"] as? String, "n_1")
        let entered = choice.fields["entered"] as? [String: Any]
        XCTAssertEqual(entered?["signature"] as? String, "3/8")
        XCTAssertEqual(entered?["pickup"] as? Int, 2)
        XCTAssertNil(entered?["quarterNotesPerMinute"], "an empty field is not entered")
        XCTAssertTrue(FrameEntry().fields.isEmpty, "{} for nothing entered, as sources.notes.frame takes it")
    }

    func testTheRecordingIsHeardWithTheReferenceAndWhatWasEntered() {
        let heard = HeardRecording(engine: "transkun", milliseconds: 60_000, parts: [(index: 0, midi: Data([1]))], levels: [])
        let choice = FrameChoice(reference: "n_1", entered: FrameEntry(quarterNotesPerMinute: 66))
        let fields = SourcesController.hearFields(heard, original: "src_rec", hint: ["signature": "3/4"], now: "", frame: choice)
        XCTAssertEqual(fields["reference"] as? String, "n_1")
        XCTAssertEqual((fields["entered"] as? [String: Any])?["quarterNotesPerMinute"] as? Int, 66)
        XCTAssertEqual((fields["hint"] as? [String: Any])?["signature"] as? String, "3/4", "the hint still goes; what was entered comes first in music-core")
        XCTAssertNil(SourcesController.hearFields(heard, original: "src_rec", hint: nil, now: "").index(forKey: "reference"))
    }

    func testTheTempoTypedStaysInWhatTheFacadeTakes() {
        XCTAssertEqual(FrameEntry.tempo(typed: "72"), 72)
        XCTAssertNil(FrameEntry.tempo(typed: ""), "E-frame-2: empty is not entered")
        XCTAssertNil(FrameEntry.tempo(typed: "0"), "E-frame-2: music-core takes 1 or more")
        XCTAssertEqual(FrameEntry.tempo(typed: "1a2"), 12, "digits only, as pasted")
        XCTAssertEqual(FrameEntry.tempo(typed: "12345"), 123, "three digits at most")
    }

    /// E-frame-3: the stepper stops a 16th short of the bar music-core gives the metre, never a rule of its own.
    func testThePickupStaysShorterThanTheBarMusicCoreGives() throws {
        let signatures = try answer(heardFrame).signatures
        XCTAssertEqual(FrameEntry().longestPickup(in: signatures), 15, "no metre entered: a 16th short of the longest bar offered")
        XCTAssertEqual(FrameEntry(signature: "3/8").longestPickup(in: signatures), 5)
        XCTAssertEqual(FrameEntry(signature: "6/8").longestPickup(in: signatures), 11)
        XCTAssertTrue(signatures.allSatisfy { FrameEntry(signature: $0.signature).longestPickup(in: signatures) > 0 })
        XCTAssertEqual(FrameEntry().longestPickup(in: []), 0, "nothing offered: no pickup to enter")
    }

    /// «Опора» lists what music-core offers, never a copy of its rule, and is first the working Notes, else the first offered.
    func testOporaIsFirstTheWorkingNotesElseTheFirstOffered() throws {
        let offered = try answer(heardFrame).offered
        XCTAssertEqual(offered.map(\.id), ["n_1", "n_3"])
        XCTAssertEqual(FrameChoice.standard(offered), "n_1", "the working Notes first (lead's decision 2)")
        let heardWorking = try answer(#"{"frame": null, "offered": [{"id": "n_3", "name": "Urtext", "working": false}], "signatures": []}"#)
        XCTAssertEqual(FrameChoice.standard(heardWorking.offered), "n_3", "E-frame-1: the working notes heard in a recording, the first Notes offered")
        XCTAssertNil(FrameChoice.standard([]), "E-frame-1: no Notes to offer, «Без опоры»")
    }

    /// E-frame-10: the Notes picked removed while «Распознать» is open, «Опора» goes back to what it is first; a pick still
    /// offered, «Без опоры» among them, stays (E-frame-9).
    func testOporaPickedStaysWhileOfferedAndGoesBackOnceItsNotesAreRemoved() throws {
        let offered = try answer(heardFrame).offered
        XCTAssertEqual(FrameChoice.kept(nil, first: true, offered: offered), "n_1", "first read: what «Опора» is first")
        XCTAssertEqual(FrameChoice.kept("n_3", first: false, offered: offered), "n_3", "a pick still offered stays")
        XCTAssertNil(FrameChoice.kept(nil, first: false, offered: offered), "«Без опоры» picked stays")
        XCTAssertEqual(FrameChoice.kept("n_3", first: false, offered: Array(offered.prefix(1))), "n_1", "the Notes picked removed")
        XCTAssertNil(FrameChoice.kept("n_1", first: false, offered: []), "no Notes left: «Без опоры»")
    }

    /// The facade writes "frame", "offered" and "signatures" always: an answer without one is broken, reported, not read.
    func testAFrameAnswerMissingAFieldIsReported() throws {
        var reported: [String] = []
        FacadeAnswer.broken = { reported.append($0) }
        defer { FacadeAnswer.broken = FacadeAnswer.loud }
        XCTAssertNil(FacadeAnswer.decode(RecordingFrameAnswer.self, #"{"frame": null, "offered": []}"#, of: "frame"))
        XCTAssertNil(FacadeAnswer.decode(RecordingFrameAnswer.self, #"{"offered": [], "signatures": []}"#, of: "frame"))
        XCTAssertEqual(reported.count, 2)
        let written = try XCTUnwrap(FacadeAnswer.decode(RecordingFrameWritten.self, heardFrame, of: "sources.notes.frame"))
        XCTAssertEqual(written.frame.reference?.name, "Henle", "sources.notes.frame's answer: the frame, with no choices")
    }

    /// E-frame-5: ⓘ lists no «Без опоры» (the switch off is it), so the Notes to switch on with are none only with none offered.
    func testTheInfoOffersNoNoneAndHasNotesWheneverAnyAreOffered() throws {
        let offered = try answer(heardFrame).offered
        XCTAssertEqual(FrameReferencePicker.choices(offered, offersNone: false), ["n_1", "n_3"])
        XCTAssertEqual(FrameReferencePicker.choices(offered, offersNone: true), ["n_1", "n_3", nil], "«Распознать» lists «Без опоры» last")
        let off = try XCTUnwrap(frame(heardFrame.replacingOccurrences(of: #""applied": true"#, with: #""applied": false"#)))
        XCTAssertNotNil(RecordingFrameInfo.reference(of: off, offered: offered))
        XCTAssertNil(RecordingFrameInfo.reference(of: off, offered: []), "only a piece with no Notes to offer")
    }

    /// The notation answer's grey notes reach what the page draws over the notes (0037 section 7).
    func testTheGreyNotesOfTheNotationAnswerReachThePerformanceLayer() {
        let grey = Engraving.greyNotes(in: ["artefacts": ["e7", "e9"]])
        XCTAssertEqual(grey, ["e7", "e9"])
        XCTAssertEqual(Engraving.greyNotes(in: [:]), [], "left out when none")
        let data = SourcesModel.performanceData(markers: [], unheard: [], greyNotes: grey, taken: [])
        XCTAssertEqual(data["artefacts"] as? [String], ["e7", "e9"])
    }

    func testTheInfoReadsTheFrameAsMusicCoreAnswersIt() throws {
        let read = try XCTUnwrap(frame(heardFrame))
        XCTAssertTrue(read.applied)
        XCTAssertEqual(read.reference?.name, "Henle")
        XCTAssertEqual(read.artefacts, ["e7", "e9"])
        XCTAssertEqual(FrameEntry(read.entered), FrameEntry(quarterNotesPerMinute: 66))
        let offered = try answer(heardFrame).offered
        let other = try XCTUnwrap(frame(heardFrame.replacingOccurrences(of: #""id": "n_1", "name": "Henle", "removed""#, with: #""id": "n_3", "name": "Urtext", "removed""#)))
        XCTAssertEqual(RecordingFrameInfo.reference(of: other, offered: offered), "n_3", "switched on again with the Notes they came from")
        XCTAssertNil(try frame(#"{"frame": null, "offered": [], "signatures": []}"#), "notes not heard: no frame")
        let removed = try XCTUnwrap(frame(heardFrame.replacingOccurrences(of: #""removed": false"#, with: #""removed": true"#)))
        XCTAssertEqual(RecordingFrameInfo.reference(of: removed, offered: offered), "n_1", "E-frame-1: removed, the working Notes")
    }

    func testTheToastSaysWhoseBarsTheNotesHaveOrWhyNot() throws {
        let en = UIText(language: "en")
        XCTAssertEqual(SourcesController.frameToast(try frame(heardFrame), text: en), "Bars and rhythm by the Notes «Henle»")
        XCTAssertEqual(SourcesController.frameToast(nil, text: en), "Bars and rhythm by the recording")
        let refused = heardFrame.replacingOccurrences(of: #""refused": null"#, with: #""refused": "18% of the notes matched""#)
        XCTAssertEqual(SourcesController.frameToast(try frame(refused), text: en), "18% of the notes matched")
        XCTAssertEqual(SourcesController.frameToast(try frame(heardFrame), text: UIText(language: "ru")), "Такты и ритм — по нотам «Henle»")
    }

    /// The facade answers `frame` on a piece whose notes were not heard, so ⓘ shows no recording notes' part.
    func testNotesNotHeardHaveNoFrame() async throws {
        let example = try XCTUnwrap(OpenPiece.example, "the example piece is in the app")
        let opened = try XCTUnwrap(facadeObject(MusicCore.open(fileName: example.fileName, data: example.data, request: #"{"language": "en", "id": "p_frame"}"#)))
        let number = Int32(opened["piece"] as? Int ?? 0)
        defer { _ = MusicCore.close(piece: number) }
        let answer = await PieceCore(piece: number).frame()
        XCTAssertNotNil(answer.value, answer.text)
        XCTAssertNil(answer.value?.frame)
        XCTAssertEqual(answer.value?.offered.first?.working, true, "the example's working Notes offered, also before any recording is heard")
        XCTAssertEqual(answer.value?.signatures.first { $0.signature == "3/4" }?.sixteenths, 12, "the metres music-core takes")
    }
}
