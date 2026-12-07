import XCTest

@testable import MotiffLab

/// A place changed and compared, and a draft's controls on request (v1.14 «Свой черновик за три шага», plan items 2 to 4):
/// «Карта» and «Полка» in the draft's row only with something to show, a place's variants with its second one; the key and
/// the tempo of a place as the seam's own step over the music-core of the tests, named in the toast and undone.
@MainActor
final class DraftPlaceChangesTests: XCTestCase {
    private var numbers: [Int32] = []

    override func tearDown() async throws {
        for number in numbers { MusicCore.close(piece: number) }
        numbers = []
    }

    // MARK: - On request (item 4)

    /// One place of one variant and an empty shelf: «Карта» and «Полка» are in «Ещё», the place's card has no variants;
    /// each comes back by itself: «Карта» with a second place or a second variant, «Полка · N» with N > 0.
    func testTheMapAndTheShelfStandInTheRowOnlyWithSomethingToShow() {
        let one = Self.place("pl_0001", variants: 1)
        let simple = Self.draft([one])
        XCTAssertFalse(DraftOnRequest.mapInRow(simple), "one place of one variant: «Карта» in «Ещё»")
        XCTAssertFalse(DraftOnRequest.shelfInRow(simple), "an empty shelf: «Полка · 0» in «Ещё»")
        XCTAssertFalse(DraftOnRequest.variantsShown(one), "no «основа», no «Взять всё уверенное»")

        XCTAssertTrue(DraftOnRequest.mapInRow(Self.draft([one, Self.place("pl_0002", variants: 1)])), "a second place")
        let two = Self.place("pl_0001", variants: 2)
        XCTAssertTrue(DraftOnRequest.mapInRow(Self.draft([two])), "a second variant")
        XCTAssertTrue(DraftOnRequest.variantsShown(two), "its variants, «основа» and «Взять всё уверенное»")
        let shelved = DraftViewAnswer.Draft(id: "d_0001", name: "Draft 1", places: [one], shelf: [.init(id: "v_0009", label: "Notes 9–12")])
        XCTAssertTrue(DraftOnRequest.shelfInRow(shelved), "«Полка · 1» in the row")
        XCTAssertFalse(DraftOnRequest.mapInRow(shelved), "the shelf alone does not bring «Карта» back")
    }

    // MARK: - The key and the tempo (item 2)

    /// A key step is a seam's offer the card makes itself: a semitone or an octave either way, named for the place in both
    /// languages; none on a guitar draft (E-draft14-4).
    func testAKeyStepIsTheSeamsStepNamedForThePlace() {
        let place = Self.place("pl_0002", label: "② Ноты 9–16", variants: 1)
        XCTAssertEqual(DraftPlaceChange.number(place), "②")
        let russian = UIText(language: "ru")
        let english = UIText(language: "en")
        let up = DraftPlaceChange.transpose(place, by: 1, russian)
        XCTAssertEqual(up, DraftSeamsAnswer.Offer(kind: "transpose", place: "pl_0002", semitones: 1, quarterNotesPerMinute: nil, label: "Место ② на полтона выше"))
        XCTAssertEqual(DraftPlaceChange.transpose(place, by: -12, english).label, "Place ② an octave lower")
        XCTAssertEqual(DraftPlaceChange.keySteps.map { russian[DraftPlaceChange.words($0).button] }, ["−½", "+½", "Октава ниже", "Октава выше"])
        for text in [russian, english] {
            for semitones in DraftPlaceChange.keySteps {
                let words = DraftPlaceChange.words(semitones)
                for key in [words.button, words.spoken, words.toast] { XCTAssertNotEqual(text[key], key, "\(text.language): \(key)") }
            }
            for key in ["drafts.change", "drafts.tempoOpen", "drafts.tempo", "drafts.tempoSpoken", "drafts.asTaken", "drafts.asTakenHint", "drafts.asNow", "drafts.asNowHint", "hints.place"] {
                XCTAssertNotEqual(text[key], key, "\(text.language): \(key)")
            }
        }
        XCTAssertEqual(DraftPlaceChange.tempo(place, 90, russian).label, "Место ②: ♩ = 90")
        XCTAssertTrue(DraftPlaceChange.keyOffered(Self.draft([place])))
        let guitar = DraftViewAnswer.Draft(id: "d_0001", name: "Guitar", places: [place], shelf: [], guitar: GuitarDraftVersion(level: .melody, strategy: .comfortable, capo: 0))
        XCTAssertFalse(DraftPlaceChange.keyOffered(guitar), "a guitar draft keeps the key it was saved in")
    }

    /// The place's tempo is the one in force at its start, in whole quarters a minute within what drafts.tempo takes; the
    /// tempo chosen is sent only once it differs, kept within 20 to 300.
    func testTheTempoIsReadAtThePlaceAndChosenWithinRange() {
        let tempos = [PlaybackAnswer.TempoChange(at: 0, microsecondsPerQuarter: 500_000), PlaybackAnswer.TempoChange(at: 1920, microsecondsPerQuarter: 750_000)]
        XCTAssertEqual(DraftPlaceChange.perMinute(at: 0, in: tempos), 120)
        XCTAssertEqual(DraftPlaceChange.perMinute(at: 1920, in: tempos), 80, "② starts at its own tempo")
        XCTAssertEqual(DraftPlaceChange.perMinute(at: 4000, in: tempos), 80)
        XCTAssertEqual(DraftPlaceChange.perMinute(at: 0, in: [.init(at: 0, microsecondsPerQuarter: 6_000_000)]), 20, "within what drafts.tempo takes")
        XCTAssertNil(DraftPlaceChange.perMinute(at: 0, in: []))

        var choice = DraftTempoChoice(80)
        XCTAssertNil(choice.changed, "its own tempo: nothing to apply")
        choice.step(by: 5)
        XCTAssertEqual(choice.changed, 85)
        choice.step(by: 500)
        XCTAssertEqual(choice.changed, 300)
        choice.step(by: -1000)
        XCTAssertEqual(choice.changed, 20)
        choice.step(by: 60)
        XCTAssertNil(choice.changed, "back to its own")
    }

    /// A one-place draft: its key moved a semitone up and its tempo set, each a step of the draft through the seam's step,
    /// the toast naming the place and the change (nothing else goes: music-core's transposition and tempo drop nothing);
    /// the view plays at the new tempo; the toast's Undo takes the last back.
    func testAPlacesKeyAndTempoAreStepsTheToastUndoes() async throws {
        let sources = try await piece()
        let draft = try await newDraft(sources, 1...4)
        let before = try await shown(draft, sources)
        let place = try XCTUnwrap(before.places.first)
        XCTAssertEqual(place.steps, 0)

        let moved = await sources.take(DraftPlaceChange.transpose(place, by: 1, sources.text), of: draft)
        XCTAssertTrue(moved, sources.status ?? "")
        XCTAssertEqual(sources.toast?.text, sources.text.format("drafts.toastHigher", "①"))
        guard case .draftStep(let undone)? = sources.toast?.undo else { return XCTFail("its toast undoes the step") }
        XCTAssertEqual(undone, draft)
        let afterKey = try await shown(draft, sources)
        XCTAssertEqual(afterKey.places.first?.steps, 1, "a step of the place")

        let set = await sources.take(DraftPlaceChange.tempo(place, 90, sources.text), of: draft)
        XCTAssertTrue(set, sources.status ?? "")
        XCTAssertEqual(sources.toast?.text, sources.text.format("drafts.toastTempo", "①", "90"))
        let view = try await shownPiece(draft, sources)
        let tempos = await PieceCore(piece: view.piece).playback().value?.tempos ?? []
        XCTAssertEqual(DraftPlaceChange.perMinute(at: view.draft.places[0].onset, in: tempos), 90, "the view plays the place at its new tempo")
        XCTAssertEqual(view.draft.places.first?.steps, 2)

        await sources.undo()
        let afterUndo = try await shown(draft, sources)
        XCTAssertEqual(afterUndo.places.first?.steps, 1, "the tempo taken back, the key kept")
    }

    // MARK: - Helpers

    private static func place(_ id: String, label: String = "① Notes 1–4", variants: Int) -> DraftViewAnswer.Place {
        let all = (0..<variants).map { DraftViewAnswer.Variant(id: "\(id)_v\($0)", label: "Notes \($0)", base: $0 == 0, steps: 0, bridge: nil, explanation: nil, anchors: nil) }
        return DraftViewAnswer.Place(id: id, label: label, onset: 0, end: 7680, firstBar: 1, lastBar: 4, steps: 0, bridge: false, variants: all)
    }

    private static func draft(_ places: [DraftViewAnswer.Place]) -> DraftViewAnswer.Draft {
        DraftViewAnswer.Draft(id: "d_0001", name: "Draft 1", places: places, shelf: [])
    }

    /// The kit's piece open in music-core in English, with its sources read.
    private func piece() async throws -> SourcesController {
        try await KitPiece.sources { numbers.append($0) }
    }

    /// A new draft of `bars` of the piece, its one place; its id.
    private func newDraft(_ sources: SourcesController, _ bars: ClosedRange<Int>) async throws -> String {
        let added = await sources.change("drafts.add", ["bars": ["first": bars.lowerBound, "last": bars.upperBound], "now": "2026-12-07T10:00:00Z"])
        return try XCTUnwrap(added?["draft"] as? String, sources.status ?? "music-core takes the fragment")
    }

    /// The draft's view as music-core opens it now (`drafts.open`, not engraved), its number closed when the test ends.
    private func shownPiece(_ draft: String, _ sources: SourcesController) async throws -> DraftViewAnswer {
        let answer = await PieceCore(piece: sources.piece).openDraft(draft)
        let view = try XCTUnwrap(answer.value, answer.message ?? "the draft opens")
        numbers.append(view.piece)
        return view
    }

    private func shown(_ draft: String, _ sources: SourcesController) async throws -> DraftViewAnswer.Draft {
        try await shownPiece(draft, sources).draft
    }
}
