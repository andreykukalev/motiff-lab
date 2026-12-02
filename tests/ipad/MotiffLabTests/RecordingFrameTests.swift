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
         "signatures": ["2/4", "3/4", "4/4", "3/8", "6/8"]}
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

    func testTheTempoTypedAndThePickupStayInWhatTheFacadeTakes() {
        XCTAssertEqual(FrameEntry.tempo(typed: "72"), 72)
        XCTAssertNil(FrameEntry.tempo(typed: ""), "E-frame-2: empty is not entered")
        XCTAssertNil(FrameEntry.tempo(typed: "0"), "E-frame-2: music-core takes 1 or more")
        XCTAssertEqual(FrameEntry.tempo(typed: "1a2"), 12, "digits only, as pasted")
        XCTAssertEqual(FrameEntry.tempo(typed: "12345"), 123, "three digits at most")
        XCTAssertEqual(FrameEntry().longestPickup, 15, "E-frame-3: a 16th less than a bar of 4/4 with no metre entered")
        XCTAssertEqual(FrameEntry(signature: "3/8").longestPickup, 5)
        XCTAssertEqual(FrameEntry(signature: "6/8").longestPickup, 11)
        XCTAssertTrue(try answer(heardFrame).signatures.allSatisfy { FrameEntry(signature: $0).longestPickup > 0 })
    }

    /// «Опора» lists what music-core offers, never a copy of its rule, and is first the working Notes, else the first offered.
    func testOporaIsFirstTheWorkingNotesElseTheFirstOffered() throws {
        let offered = try answer(heardFrame).offered
        XCTAssertEqual(offered.map(\.id), ["n_1", "n_3"])
        XCTAssertEqual(FrameChoice.standard(offered), "n_1", "the working Notes first (lead's decision 2)")
        let heardWorking = try answer(#"{"frame": null, "offered": [{"id": "n_3", "name": "Urtext", "working": false}], "signatures": ["4/4"]}"#)
        XCTAssertEqual(FrameChoice.standard(heardWorking.offered), "n_3", "E-frame-1: the working notes heard in a recording, the first Notes offered")
        XCTAssertNil(FrameChoice.standard([]), "E-frame-1: no Notes to offer, «Без опоры»")
        XCTAssertTrue(try answer(#"{"frame": null}"#).offered.isEmpty, "sources.notes.frame's answer has no choices")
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
        XCTAssertEqual(answer.value?.signatures.contains("3/4"), true, "the metres music-core takes")
    }
}
