import CoreGraphics
import XCTest

@testable import MotiffLab

/// Drafts on the iPad (v1.1, ADR 0034 section 9 step 5): a fragment added from the sheet (its choices and words in
/// `DraftSheetTests`), and a draft's tab in the switch, which opens the draft by `drafts.open` over the music-core of the
/// tests, never as Notes, with its places' labels for the score.
@MainActor
final class DraftsTests: XCTestCase {
    private var opened: [Int32] = []

    override func tearDown() async throws {
        for piece in opened { MusicCore.close(piece: piece) }
        opened = []
    }

    /// The card offers only what music-core takes: an open occurrence every step, a hand only over bars with notes (an
    /// inserted bar not yet put in has none), one taken or left nothing; «Взять везде · N» counts the open ones. Its words,
    /// and the place «↻ Место» loops.
    func off_testTheCardOffersOnlyTheStepsMusicCoreTakes() throws {
        let json = #"""
        {"draft": "dr_0001", "place": "pl_0001", "base": "va_0000", "total": 1, "taken": 0, "sure": 1, "techniques": [{"number": 1, "variant": "va_0001",
        "kind": "octave", "label": "октава", "inferred": true, "confidence": 90, "sure": true, "state": "open", "occurrences": [
        {"bar": 4, "firstBar": 4, "lastBar": 4, "onset": 5760, "end": 7200, "confidence": 90, "matched": 3, "total": 4, "state": "open",
         "inBase": {"onset": 5760, "end": 7200}, "inVariant": {"onset": 0, "end": 1440}, "recording": null},
        {"bar": 6, "firstBar": 6, "lastBar": 6, "onset": 8640, "end": 8640, "confidence": 80, "matched": 0, "total": 2, "state": "open",
         "inBase": {"onset": 8640, "end": 8640}, "inVariant": {"onset": 2880, "end": 4320}, "recording": {"project": "p_1", "original": "src_rec", "from": 3000, "to": 4500}},
        {"bar": 8, "firstBar": 8, "lastBar": 8, "onset": 11520, "end": 12960, "confidence": 90, "matched": 4, "total": 4, "state": "taken",
         "inBase": {"onset": 11520, "end": 12960}, "inVariant": {"onset": 5760, "end": 7200}, "recording": null},
        {"bar": 9, "firstBar": 9, "lastBar": 9, "onset": 12960, "end": 14400, "confidence": 90, "matched": 1, "total": 1, "state": "left",
         "inBase": {"onset": 12960, "end": 14400}, "inVariant": {"onset": 7200, "end": 8640}, "recording": null}]}]}
        """#
        let read = try XCTUnwrap(FacadeAnswer.decode(DraftTechniquesAnswer.self, json, of: "drafts.techniques"))
        let model = DraftTechniquesModel()
        model.keep([read])
        let offers = model.spots.map(\.offer)
        XCTAssertEqual(offers.map(\.steps), [true, true, false, false])
        XCTAssertEqual(offers.map(\.hands), [true, false, false, false], "no hand over a bar not yet put in")
        XCTAssertEqual(offers.map(\.everywhere), [2, 2, 2, 2], "«Взять везде · 2»: the open ones")
        let russian = UIText(language: "ru")
        XCTAssertEqual(model.spots.map { DraftTechniquesModel.status($0, russian) }, [
            "уверенно · 3 из 4 нот на месте", "уверенно · 0 из 2 нот на месте", "уверенно · 4 из 4 нот на месте · взят",
            "уверенно · 1 из 1 ноты на месте · оставлен как в основе",
        ])
        XCTAssertEqual(model.spots[1].occurrence.recording?.from, 3000, "heard from a recording's stretch")
        XCTAssertTrue(model.spots[1].heard(variant: false).span.isEmpty, "an inserted bar: no base to hear")
        XCTAssertEqual(model.spots[2].heard(variant: false).variant, "va_0000", "taken: the base, opened alone")
        XCTAssertEqual(model.spots[2].heard(variant: false).span, 11520..<12960)
        XCTAssertEqual(model.spots[2].heard(variant: true).variant, "va_0001")

        // «↻ Место»: the picked occurrence's place, else the one at the playhead, else the first.
        let places = [
            DraftViewAnswer.Place(id: "pl_0001", label: "① Notes 1–9", onset: 0, end: 14400, firstBar: 1, lastBar: 9, steps: 0, bridge: false, variants: []),
            DraftViewAnswer.Place(id: "pl_0002", label: "② Notes 10–12", onset: 14400, end: 18720, firstBar: 10, lastBar: 12, steps: 0, bridge: false, variants: []),
        ]
        XCTAssertEqual(DraftTechniquesModel.place(among: places, picked: model.spots[0], at: 15000)?.id, "pl_0001")
        XCTAssertEqual(DraftTechniquesModel.place(among: places, picked: nil, at: 15000)?.id, "pl_0002")
        XCTAssertEqual(DraftTechniquesModel.place(among: places, picked: nil, at: 99999)?.id, "pl_0001")
        XCTAssertNil(DraftTechniquesModel.place(among: [], picked: nil, at: 0))
    }

    /// The draft opened to be shown, closed when the test ends.
    private func draftView(_ draft: SourceLayers.Draft, _ sources: SourcesController) async throws -> OpenPiece {
        let opening = await sources.openDraft(draft)
        let shown = try XCTUnwrap(opening, sources.status ?? "")
        opened.append(shown.id)
        return shown
    }
}
