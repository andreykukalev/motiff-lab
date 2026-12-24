import XCTest

@testable import MotiffLab

/// The «В черновик» sheet's choices (`DraftChoice`, from music-core's `drafts.sheet`) and words: since v1.14 (plan items 1
/// and 5) a new draft first, «Новый черновик · такты 9–16», the same music still offered first, and where a fragment went
/// said in words. Split from `DraftsTests` (v1.14), which keeps a draft's Sources, view and steps.
@MainActor
final class DraftSheetTests: XCTestCase {
    private func sheet(_ json: String) throws -> DraftSheetAnswer {
        try XCTUnwrap(FacadeAnswer.decode(DraftSheetAnswer.self, json, of: "drafts.sheet"))
    }

    /// A piece with no draft yet: the fragment starts a new one, as its first place, and nothing else is offered.
    func off_testWithNoDraftTheFragmentStartsANewOne() throws {
        let first = try sheet(#"{"parts": ["all", "right", "left"], "part": "all", "notes": 27, "newName": "Черновик 1", "drafts": [], "suggested": null}"#)
        let choice = DraftChoice.first(first, part: first.part)
        XCTAssertEqual(choice.into, .new)
        XCTAssertEqual(choice.way.drop, .place)
        XCTAssertEqual(DraftChoice.ways(nil), [DraftChoice.Way(drop: .place)], "a new draft takes it as its first place only")
        let fields = choice.fields(span: 1440..<2880, now: "2026-11-20T10:00:00Z")
        XCTAssertNil(fields["draft"], "no draft named: music-core makes a new one")
        XCTAssertEqual(fields["drop"] as? String, "place")
        XCTAssertEqual(fields["part"] as? String, "all")
        XCTAssertEqual(fields["span"] as? [String: Int], ["onset": 1440, "end": 2880])
        XCTAssertNil(fields["place"])
    }

    /// The same music in a place of a draft: that draft, as a variant of that place, is offered first, with its percentage;
    /// then a variant of each other place (without one where it is not the same music), a new place at the end and the
    /// shelf.
    func off_testTheSameMusicIsOfferedFirstAsAVariantOfItsPlace() throws {
        let read = try sheet(#"""
        {"parts": ["all", "right", "left", "melody"], "part": "all", "notes": 27, "newName": "Draft 3",
         "drafts": [
           {"id": "d_1", "name": "Draft 1", "suggested": "pl_2", "places": [
             {"id": "pl_1", "label": "① Notes 1–4", "percent": 60, "sameMusic": true},
             {"id": "pl_2", "label": "② Notes 5–8", "percent": 100, "sameMusic": true},
             {"id": "pl_3", "label": "③ Notes 9–12", "percent": 20, "sameMusic": false}]},
           {"id": "d_2", "name": "Draft 2", "suggested": null, "places": [{"id": "pl_1", "label": "① Notes 1–4", "percent": 0, "sameMusic": false}]}],
         "suggested": {"draft": "d_1", "place": "pl_2", "percent": 100}}
        """#)
        let choice = DraftChoice.first(read, part: "all")
        XCTAssertEqual(choice.into, .draft("d_1"), "the draft music-core suggests, not the latest")
        XCTAssertEqual(choice.way, DraftChoice.Way(drop: .variant, place: "pl_2", label: "② Notes 5–8", percent: 100))
        let ways = DraftChoice.ways(DraftChoice.draft(.draft("d_1"), in: read))
        XCTAssertEqual(ways.map(\.drop), [.variant, .variant, .variant, .place, .shelf])
        XCTAssertEqual(ways.compactMap(\.place), ["pl_2", "pl_1", "pl_3"], "the suggested place first, the others that are the same music, then the rest")
        XCTAssertEqual(ways.map(\.percent), [100, 60, nil, nil, nil], "how much is the same music only where it is")
        let fields = choice.fields(span: 0..<2880, now: "now")
        XCTAssertEqual(fields["draft"] as? String, "d_1")
        XCTAssertEqual(fields["drop"] as? String, "variant")
        XCTAssertEqual(fields["place"] as? String, "pl_2")

        let other = DraftChoice.first(read, part: "right", into: .draft("d_2"))
        XCTAssertEqual(other.into, .draft("d_2"), "the draft the player chose stays as the part changes")
        XCTAssertEqual(other.way.drop, .place, "no same music there: a new place at the end")
        XCTAssertEqual(DraftChoice.ways(DraftChoice.draft(.draft("d_2"), in: read)), [
            DraftChoice.Way(drop: .variant, place: "pl_1", label: "① Notes 1–4"), DraftChoice.Way(drop: .place), DraftChoice.Way(drop: .shelf),
        ], "a variant of any place can be chosen")
        XCTAssertEqual(other.part, "right")
        XCTAssertEqual(DraftChoice.first(read, part: "all", into: .new).into, .new)
        XCTAssertEqual(DraftChoice.first(read, part: "all", into: .draft("d_gone")).into, .draft("d_1"), "a draft no longer there gives way")
    }

    /// No same music anywhere: a new draft first, though the piece has drafts (v1.14, the lead's decision 2); a draft
    /// chosen under «Добавить в черновик…» takes it as a new place at the end, or on the shelf.
    func off_testWithoutTheSameMusicANewDraftComesFirst() throws {
        let read = try sheet(#"""
        {"parts": ["all"], "part": "all", "notes": 4, "newName": "Draft 3",
         "drafts": [{"id": "d_1", "name": "Draft 1", "suggested": null, "places": []}, {"id": "d_2", "name": "Draft 2", "suggested": null, "places": []}],
         "suggested": null}
        """#)
        let choice = DraftChoice.first(read, part: "all")
        XCTAssertEqual(choice.into, .new, "not the latest draft")
        XCTAssertEqual(choice.way.drop, .place)
        XCTAssertNil(choice.fields(span: 0..<480, now: "now")["draft"], "music-core makes a new one")
        let chosen = DraftChoice.first(read, part: "all", into: .draft("d_2"))
        XCTAssertEqual(chosen.way.drop, .place)
        XCTAssertEqual(DraftChoice.ways(read.drafts.last).map(\.drop), [.place, .shelf])
        XCTAssertEqual(chosen.fields(span: 0..<480, now: "now")["drop"] as? String, "place")
    }

    /// Another piece's draft (v1.2, collage, the plan's answer 5): only a new place at the end or the shelf, whatever this
    /// piece's same music; the draft named, its file sent by the controller; chosen, it stays as the part changes.
    func off_testAnotherPiecesDraftTakesANewPlaceOrTheShelf() throws {
        let read = try sheet(#"""
        {"parts": ["all", "right"], "part": "all", "notes": 4, "newName": "Draft 2",
         "drafts": [{"id": "d_1", "name": "Draft 1", "suggested": "pl_1", "places": [{"id": "pl_1", "label": "① Notes 1–4", "percent": 100, "sameMusic": true}]}],
         "suggested": {"draft": "d_1", "place": "pl_1", "percent": 100}}
        """#)
        let other = DraftChoice.Into.elsewhere(DraftChoice.Elsewhere(file: URL(fileURLWithPath: "/tmp/Ode.motiff.json"), draft: "d_0001", name: "Ode", piece: "Ode to Joy"))
        XCTAssertEqual(DraftChoice.ways(other, in: read), [DraftChoice.Way(drop: .place), DraftChoice.Way(drop: .shelf)])
        XCTAssertEqual(DraftChoice.ways(.draft("d_1"), in: read).first?.percent, 100, "this piece's drafts as before")
        let choice = DraftChoice.first(read, part: "right", into: other)
        XCTAssertEqual(choice.into, other)
        XCTAssertEqual(choice.way, DraftChoice.Way(drop: .place), "a new place at the end first")
        let fields = choice.fields(span: 0..<1920, now: "now")
        XCTAssertEqual(fields["draft"] as? String, "d_0001")
        XCTAssertEqual(fields["drop"] as? String, "place")
        XCTAssertEqual(fields["part"] as? String, "right")
        XCTAssertNil(fields["place"])
        XCTAssertNil(fields["into"])
        XCTAssertNil(fields["file"], "the file's text is read as it is sent")
    }
}
