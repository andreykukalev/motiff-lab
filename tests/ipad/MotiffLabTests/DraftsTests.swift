import CoreGraphics
import XCTest

@testable import MotiffLab

/// Drafts on the iPad (v1.1, ADR 0034 section 9 step 5): the «В черновик» sheet's choices (`DraftChoice`, from music-core's
/// `drafts.sheet`), and a draft's tab in the switch, which opens the draft by `drafts.open` over the music-core of the
/// tests, never as Notes, with its places' labels for the score.
@MainActor
final class DraftsTests: XCTestCase {
    private var opened: [Int32] = []

    override func tearDown() async throws {
        for piece in opened { MusicCore.close(piece: piece) }
        opened = []
    }

    private func sheet(_ json: String) throws -> DraftSheetAnswer {
        try XCTUnwrap(FacadeAnswer.decode(DraftSheetAnswer.self, json, of: "drafts.sheet"))
    }

    /// A piece with no draft yet: the fragment starts a new one, as its first place, and nothing else is offered.
    func testWithNoDraftTheFragmentStartsANewOne() throws {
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
    func testTheSameMusicIsOfferedFirstAsAVariantOfItsPlace() throws {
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
    func testWithoutTheSameMusicANewDraftComesFirst() throws {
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

    /// Where the fragment went into a draft that is there, in words (v1.14 plan item 5): the place it is a variant of by
    /// music-core's label, a new place at the end, the shelf; nothing for a new draft (its toast) nor another piece's (its own).
    func testWhereTheFragmentWentIsSaidInWords() throws {
        let read = try sheet(#"""
        {"parts": ["all"], "part": "all", "notes": 4, "newName": "Черновик 2",
         "drafts": [{"id": "d_1", "name": "Черновик 1", "suggested": "pl_1", "places": [{"id": "pl_1", "label": "① Ноты 9–16", "percent": 86, "sameMusic": true}]}],
         "suggested": {"draft": "d_1", "place": "pl_1", "percent": 86}}
        """#)
        let russian = UIText(language: "ru")
        let words = { (choice: DraftChoice) in choice.added(in: read).map { russian.format($0.key, $0.values) } }
        let variant = DraftChoice.first(read, part: "all")
        XCTAssertEqual(words(variant), "Добавлено в «Черновик 1»: ① Ноты 9–16")
        XCTAssertEqual(words(DraftChoice(part: "all", into: .draft("d_1"), way: DraftChoice.Way(drop: .place))), "Добавлено в «Черновик 1»: новое место в конце")
        XCTAssertEqual(words(DraftChoice(part: "all", into: .draft("d_1"), way: DraftChoice.Way(drop: .shelf))), "Добавлено в «Черновик 1»: на полку")
        XCTAssertNil(DraftChoice.first(read, part: "all", into: .new).added(in: read), "a new draft: its toast «Создан черновик «…»»")
        let other = DraftChoice.Elsewhere(file: URL(fileURLWithPath: "/tmp/b.motiff.json"), draft: "d_9", name: "Черновик 1", piece: "B")
        XCTAssertNil(DraftChoice(part: "all", into: .elsewhere(other), way: DraftChoice.Way(drop: .place)).added(in: read), "another piece's: its own toast")
        for language in ["en", "ru"] {
            let text = UIText(language: language)
            for key in ["drafts.addedVariant", "drafts.addedPlace", "drafts.addedShelf", "drafts.addTo", "drafts.newTitle"] {
                XCTAssertNotEqual(text[key], key, "\(language): \(key)")
            }
        }
        let shown = ScoreController()
        shown.showNotice("drafts.addedShelf", ["Черновик 1"])
        XCTAssertEqual(shown.notice?.key, "drafts.addedShelf")
        XCTAssertEqual(shown.notice.map { russian.format($0.key, $0.values) }, "Добавлено в «Черновик 1»: на полку", "the notice over the pill says it")
    }

    func testThePartsAreWordedInBothLanguages() {
        for language in ["en", "ru"] {
            let text = UIText(language: language)
            for part in ["all", "right", "left", "melody"] {
                XCTAssertFalse(DraftChoice.word(part: part, text).hasPrefix("drafts."), "\(language): \(part)")
            }
        }
        XCTAssertEqual(DraftChoice.word(part: "right", UIText(language: "ru")), "Правая рука")
    }

    /// The card «Новый черновик» (v1.4, F4): «Создать» and where it comes from, in both languages; and no «Как» to choose,
    /// as a new draft starts only with the fragment as its first place. Since v1.14 the sheet's title says the bars
    /// («Новый черновик · такты 9–16») and the card «Из тактов 9–16», in place of «Основа: выделенные ноты».
    func testTheNewDraftCardIsWordedInBothLanguages() {
        for language in ["en", "ru"] {
            let text = UIText(language: language)
            for key in ["drafts.create", "drafts.newBase", "drafts.new", "drafts.fromBars.one", "drafts.fromBars.range", "drafts.fromBars.pickup", "drafts.fromBars.fromPickup"] {
                XCTAssertNotEqual(text[key], key, "\(language): \(key)")
            }
        }
        let russian = UIText(language: "ru")
        XCTAssertEqual(russian["drafts.create"], "Создать")
        XCTAssertEqual(russian.format("drafts.newTitle", barsText(9, 16, russian)), "Новый черновик · такты 9–16")
        XCTAssertEqual(russian.format("drafts.sheetTitle", barsText(9, 16, russian)), "В черновик · такты 9–16")
        XCTAssertEqual(russian.format("drafts.newBase", barsText(9, 16, russian, in: "drafts.fromBars"), DraftChoice.word(part: "left", russian)), "Из тактов 9–16 · Левая рука")
        XCTAssertEqual(barsText(9, 9, russian, in: "drafts.fromBars"), "Из такта 9")
        XCTAssertEqual(barsText(0, 0, russian, in: "drafts.fromBars"), "Из затакта")
        XCTAssertEqual(barsText(0, 3, russian, in: "drafts.fromBars"), "Из затакта – такта 3")
        XCTAssertEqual(barsText(9, 16, russian), "такты 9–16", "the bars as before elsewhere")
        XCTAssertEqual(DraftChoice.ways(nil).count, 1, "one way only, so the card shows no «Как»")
    }

    /// A fragment added from the sheet is a draft in Sources, its view last in the switch with its name; picked there, the
    /// draft opens by `drafts.open` on a screen of its own (never as Notes), its places with it for the labels above them.
    func testADraftsTabOpensTheDraftWithItsPlaces() async throws {
        let (workspace, piece) = try await sourced()
        let new = DraftChoice(part: "all", into: .new, way: DraftChoice.Way(drop: .place))
        let added = await workspace.sources.addToDraft(new, span: 0..<1440, from: piece.id)
        XCTAssertTrue(added, workspace.sources.status ?? "")

        let layers = workspace.sources.layers
        let draft = try XCTUnwrap(layers.drafts.first)
        XCTAssertEqual(layers.drafts.count, 1)
        XCTAssertEqual(draft.places, 1)
        // v1.14 plan item 1: made from a selection, as the key's and the guitar's, its toast «Создан черновик «…»» with
        // «Отменить», which the draft's view shows (`DraftStepToast`).
        XCTAssertEqual(workspace.sources.toast?.undo, .draftMade(draft.id))
        XCTAssertEqual(workspace.sources.toast?.text, workspace.sources.text.format("drafts.toastMade", draft.name))
        let tab = try XCTUnwrap(layers.views.last, "a draft's view comes last")
        XCTAssertEqual(tab.kind, "draft")
        XCTAssertEqual(tab.id, draft.id)
        XCTAssertEqual(SourceLayers.word(tab, UIText.current), draft.name, "its name is its word in the switch")
        XCTAssertEqual(SourceLayers.pictogram(tab), "assemble")

        let shown = expectation(description: "the draft is shown")
        var view: ScoreScreenContent.ShownView?
        workspace.pickView(tab, switchView: nil, text: UIText.current) { picked in
            view = picked
            shown.fulfill()
        }
        await fulfillment(of: [shown], timeout: 20)
        let screen = try XCTUnwrap(view)
        opened.append(screen.piece.id)
        XCTAssertFalse(screen.pdf)
        XCTAssertNotEqual(screen.piece.id, piece.id, "a number of its own, only to be shown")
        XCTAssertEqual(screen.piece.title, draft.name)
        let places = try XCTUnwrap(screen.piece.draft?.places)
        XCTAssertEqual(places.count, 1)
        XCTAssertEqual(places[0].firstBar, 0, "Für Elise starts with its pickup, bar 0, and so does the place taken from 0")
        XCTAssertTrue(places[0].label.hasPrefix("①"), places[0].label)
        XCTAssertFalse(workspace.panels[.versions], "nothing went wrong, so Sources did not open")

        // On the draft's own screen the labels stand above each place's start; a tap there selects the place.
        let draftView = ScoreWorkspace(piece: screen.piece, viewing: "view only")
        draftView.score.show(screen.piece, dark: false)
        let markers = draftView.score.placeMarkers
        XCTAssertEqual(markers.count, 1)
        XCTAssertEqual(markers[0]["text"] as? String, places[0].label)
        XCTAssertEqual(markers[0]["place"] as? Bool, true)
        XCTAssertEqual(markers[0]["bar"] as? Int, 0, "the bar the label's tap posts")
        XCTAssertFalse(draftView.score.pickPlace(startingAt: 99), "no place starts there")
        XCTAssertFalse(draftView.score.pickPlace(startingAt: 1), "bar 1 is inside the place, not its start")
        XCTAssertTrue(draftView.score.pickPlace(startingAt: 0))
        for _ in 0..<100 where draftView.score.selectionModel.selection == nil { try await Task.sleep(for: .milliseconds(50)) }
        let selected = try XCTUnwrap(draftView.score.selectionModel.selection, "music-core selects on a draft's view")
        XCTAssertEqual(selected.onset, Double(places[0].onset))
        // v1.4 F3: the label's tap also opens the place's ▾ menu (its card) at the label; any other card goes.
        XCTAssertNil(draftView.score.seamsModel.label)
        draftView.score.pickMarker(.performanceBar(0, left: 12, bottom: 34))
        XCTAssertEqual(draftView.score.seamsModel.label, DraftSeamsModel.LabelPick(place: places[0].id, at: CGPoint(x: 12, y: 34)), "a place of notes, not only a bridge")
        XCTAssertNil(draftView.score.draftModel.picked)
        draftView.score.handle(.markMoved(CGPoint(x: 12, y: 90)))
        XCTAssertEqual(draftView.score.seamsModel.label?.at, CGPoint(x: 12, y: 90), "scrolled or laid out again, the ▾ menu stays under its label (r-1)")
        draftView.score.seamsModel.close()
        XCTAssertNil(draftView.score.seamsModel.label)
        draftView.score.pickLabel(99, left: 0, bottom: 0)
        XCTAssertNil(draftView.score.seamsModel.label, "no place starts at bar 99: no card")
        // DRAFT-05: «Скрыть номера» puts an open ▾ menu away, and the label's tap then only selects the place; no card opens.
        draftView.score.pickMarker(.performanceBar(0, left: 12, bottom: 34))
        XCTAssertNotNil(draftView.score.seamsModel.label)
        draftView.score.hideTechniqueNumbers(true)
        XCTAssertNil(draftView.score.seamsModel.label, "the ▾ menu goes with the numbers")
        draftView.score.selectionModel.answered(nil)
        draftView.score.pickMarker(.performanceBar(0, left: 12, bottom: 34))
        XCTAssertNil(draftView.score.seamsModel.label, "numbers hidden: no ▾ menu")
        for _ in 0..<100 where draftView.score.selectionModel.selection == nil { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertEqual(draftView.score.selectionModel.selection?.onset, Double(places[0].onset), "the place is still selected")
        draftView.score.hideTechniqueNumbers(false)
        XCTAssertNil(draftView.draftOwner(under: workspace.sources), "no «Черновик» on a draft's own view")
        XCTAssertTrue(workspace.score.placeMarkers.isEmpty, "the piece itself is no draft")
        XCTAssertTrue(workspace.draftOwner(under: nil) === workspace.sources, "on the piece, its own drafts")

        // The phrases' marks stand only on the working notes, where they are edited (v1.2 i-2): none on a draft's view.
        XCTAssertTrue(screen.piece.shownOnly)
        await draftView.score.selectionModel.loadPhrases(of: screen.piece.id)
        XCTAssertNotNil(draftView.score.selectionModel.phrases, "the draft's phrases are read, for ‹ ›")
        XCTAssertEqual((draftView.score.phraseMarks["phrases"] as? [[String: Any]])?.count, 0, "no phrase marks on a draft's view")
        XCTAssertEqual((draftView.score.phraseMarks["sections"] as? [[String: Any]])?.count, 0)
        workspace.score.show(piece, dark: false)
        await workspace.score.selectionModel.loadPhrases(of: piece.id)
        XCTAssertFalse((workspace.score.phraseMarks["phrases"] as? [[String: Any]] ?? []).isEmpty, "the working notes have them")
    }

    /// Notes shown over the piece (`sources.notes.open`): a passage is selected there, music-core answering on a view only
    /// to be shown, and goes into a draft of the piece they were opened from, sent to the shown notes' number.
    func testAFragmentSelectedOnNotesShownOverThePieceGoesIntoItsDraft() async throws {
        let (workspace, piece) = try await sourced()
        let working = try XCTUnwrap(workspace.sources.layers.notes(workspace.sources.layers.working))
        let openedNotes = await workspace.sources.openNotes(working, title: "Notes", at: nil)
        let shown = try XCTUnwrap(openedNotes, workspace.sources.status ?? "")
        opened.append(shown.id)
        XCTAssertNotEqual(shown.id, piece.id)
        let view = ScoreWorkspace(piece: shown, viewing: "view only")
        view.score.show(shown, dark: false)
        await view.score.select(request: #"{"bars": {"first": 1, "last": 2}}"#, step: false)
        XCTAssertNotNil(view.score.selectionModel.selection, workspace.sources.status ?? "")
        XCTAssertTrue(view.draftOwner(under: workspace.sources) === workspace.sources, "the piece under the view owns its drafts")
        await view.score.selectionModel.loadPhrases(of: shown.id)
        XCTAssertEqual((view.score.phraseMarks["phrases"] as? [[String: Any]])?.count, 0, "no phrase marks on Notes shown over the piece")

        let request = try XCTUnwrap(view.draftSheet())
        XCTAssertEqual(request.piece, shown.id)
        XCTAssertEqual(request.bars, 1...2, "the bars selected, for the sheet's title and the card")
        XCTAssertNil(request.into)
        let added = await workspace.sources.addToDraft(DraftChoice(part: "all", into: .new, way: DraftChoice.Way(drop: .place)), span: request.span, from: request.piece)
        XCTAssertTrue(added, workspace.sources.status ?? "")
        XCTAssertEqual(workspace.sources.layers.drafts.count, 1)
    }

    /// «Создать» on the sheet (v1.14 plan item 1, E-draft14-1): the draft made and its id handed to the screen, which opens
    /// it; its toast's «Отменить» takes it away again (`drafts.remove`), as the key's and the guitar's do.
    func testANewDraftsToastTakesItAway() async throws {
        let (workspace, piece) = try await sourced()
        let sources = workspace.sources
        let new = DraftChoice(part: "all", into: .new, way: DraftChoice.Way(drop: .place))
        let made = await sources.createDraft(new, span: 0..<1440, from: piece.id)
        let draft = try XCTUnwrap(made, sources.status ?? "")
        XCTAssertEqual(sources.layers.drafts.map(\.id), [draft])
        XCTAssertEqual(sources.toast?.undo, .draftMade(draft))
        await sources.undo()
        XCTAssertTrue(sources.layers.drafts.isEmpty, "«Отменить» takes the draft away")
        XCTAssertNil(sources.toast)
        let into = await sources.createDraft(DraftChoice(part: "all", into: .draft(draft), way: DraftChoice.Way(drop: .place)), span: 0..<1440, from: piece.id)
        XCTAssertNil(into, "only a new draft is created")
    }

    /// «Новый черновик» with nothing selected: Sources gives way to the notes and the hint to select them shows; no empty
    /// draft is made. With a passage selected, the sheet opens for a new draft.
    func testANewDraftAsksForNotesUntilSomeAreSelected() async throws {
        let (workspace, piece) = try await sourced()
        workspace.change(.open(.versions))
        XCTAssertNil(workspace.newDraft(), "no empty draft")
        XCTAssertFalse(workspace.panels[.versions], "Sources gives way to the notes")
        XCTAssertEqual(workspace.score.notice?.key, "drafts.selectNotes")
        XCTAssertTrue(workspace.sources.layers.drafts.isEmpty)

        workspace.score.show(piece, dark: false)
        await workspace.score.select(request: #"{"bars": {"first": 1, "last": 2}}"#, step: false)
        let request = try XCTUnwrap(workspace.newDraft())
        XCTAssertEqual(request.into, .new)
        XCTAssertEqual(request.piece, piece.id)
    }

    /// «Удалить…» on a draft's row: only the draft goes, and the toast's Undo writes the project file back as it was and
    /// opens the piece again from it.
    func testADraftIsRemovedAndTheToastUndoesIt() async throws {
        let (workspace, piece) = try await sourced()
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).motiff.json")
        addTeardownBlock { try? FileManager.default.removeItem(at: file) }
        let sources = workspace.sources
        await sources.load(piece: piece.id, file: file)
        var reopened = 0
        sources.reopen = { reopened += 1 }
        let added = await sources.addToDraft(DraftChoice(part: "all", into: .new, way: DraftChoice.Way(drop: .place)), span: 0..<1440, from: piece.id)
        XCTAssertTrue(added, sources.status ?? "")
        let draft = try XCTUnwrap(sources.layers.drafts.first)

        await sources.removeDraft(draft)
        XCTAssertTrue(sources.layers.drafts.isEmpty)
        XCTAssertNotNil(sources.layers.working, "its notes stay")
        XCTAssertFalse(try String(contentsOf: file, encoding: .utf8).contains(draft.id), "saved at once")
        guard case .restore(let before)? = sources.toast?.undo else { return XCTFail("the toast undoes it") }
        XCTAssertTrue(before.contains(draft.id))
        await sources.undo()
        XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), before, "the file as it was")
        XCTAssertEqual(reopened, 1, "the piece opens again from it")
    }

    /// A draft whose place has a variant (Für Elise bars 1–4, and 5–8 added to it): its view numbers the приём above its
    /// bar, a tap picks it, «Взять везде» takes it (saved, its toast undoes it with `drafts.undo`), the view opened again
    /// at it shows it taken, the hand and «Оставить» are steps too, and Sources counts what is taken.
    func testAPriyomIsNumberedTakenAndUndone() async throws {
        let (workspace, _) = try await sourced()
        let sources = workspace.sources
        let first = await sources.change("drafts.add", ["bars": ["first": 1, "last": 4], "now": "2026-11-20T10:00:00Z"])
        XCTAssertNotNil(first, sources.status ?? "")
        let draft = try XCTUnwrap(sources.layers.drafts.first)
        var view = try await draftView(draft, sources)
        let place = try XCTUnwrap(view.draft?.places.first)
        let variant = await sources.change("drafts.add", ["bars": ["first": 5, "last": 8], "draft": draft.id, "drop": "variant", "place": place.id, "now": "2026-11-20T10:05:00Z"])
        XCTAssertNotNil(variant, sources.status ?? "")
        view = try await draftView(draft, sources)

        let screen = ScoreWorkspace(piece: view, viewing: "view only")
        let model = screen.score.draftModel
        await model.load(view.draft, on: view.id)
        let spot = try XCTUnwrap(model.spots.first, "Für Elise's bar 8 against bar 4: one приём")
        XCTAssertEqual(model.total, 1)
        XCTAssertEqual(model.taken, 0)
        XCTAssertTrue(spot.technique.inferred)
        let numbers = screen.score.placeMarkers.filter { $0["technique"] != nil }
        XCTAssertEqual(numbers.count, 1, "one number above its bar, beside the place's label")
        XCTAssertEqual(numbers[0]["text"] as? String, String(spot.technique.number))
        XCTAssertEqual(numbers[0]["state"] as? String, "open")
        XCTAssertEqual(model.pick(spot.key, at: CGPoint(x: 10, y: 20)), spot)
        XCTAssertEqual(model.picked?.at, CGPoint(x: 10, y: 20), "its card at the number")
        screen.score.handle(.markMoved(CGPoint(x: 10, y: 260)))
        XCTAssertEqual(model.picked?.at, CGPoint(x: 10, y: 260), "the page scrolled: the card stays under its number (r-1)")
        XCTAssertEqual(model.step(1), spot, "the last stays the current one")
        XCTAssertFalse(model.moveCard(to: CGPoint(x: 1, y: 2)))
        XCTAssertNil(model.picked?.at, "stepping shows no card, and none moves")
        XCTAssertTrue(screen.score.canHear(spot, variant: false), "the base's own notes there")
        XCTAssertNil(spot.occurrence.recording, "not heard from a recording")
        XCTAssertTrue(screen.score.canHear(spot, variant: true), "the variant's own notes, opened alone")
        let variantNotes = await DraftTechniquesModel.playback(spot, variant: true, on: view.id)
        XCTAssertFalse(variantNotes?.notes.isEmpty ?? true, "the variant's music, opened alone and closed again")
        XCTAssertEqual(spot.offer, DraftTechniquesModel.Offer(steps: true, hands: true, everywhere: 1), "open: every step")
        XCTAssertTrue(model.stepping, "the pill's ‹ ›, in place of the phrase's")
        let looped = DraftTechniquesModel.place(among: view.draft?.places ?? [], picked: model.picked?.spot, at: 0)
        XCTAssertEqual(looped?.id, spot.place, "«↻ Место» loops the current occurrence's place")

        let taken = await sources.take(spot, here: false)
        XCTAssertTrue(taken, sources.status ?? "")
        guard case .draftStep(let undone)? = sources.toast?.undo else { return XCTFail("its toast undoes the step") }
        XCTAssertEqual(undone, draft.id)
        let reopened = await sources.openDraft(draft, at: spot.span.lowerBound)
        let again = try XCTUnwrap(reopened, sources.status ?? "")
        opened.append(again.id)
        XCTAssertEqual(again.landing, .tick(spot.span.lowerBound), "opened again where the приём is")
        await model.load(again.draft, on: again.id)
        let takenSpot = try XCTUnwrap(model.spots.first)
        XCTAssertEqual(takenSpot.occurrence.state, "taken")
        XCTAssertTrue(screen.score.canHear(takenSpot, variant: false), "taken: «Как в нотах» still hears the base, opened alone")
        XCTAssertTrue(screen.score.canHear(takenSpot, variant: true))
        let baseNotes = await DraftTechniquesModel.playback(takenSpot, variant: false, on: again.id)
        XCTAssertFalse(baseNotes?.notes.isEmpty ?? true, "the base's music over its own ticks")
        XCTAssertEqual(sources.layers.drafts.first?.taken, 1, "the Sources tally, from music-core")
        XCTAssertEqual(takenSpot.offer, DraftTechniquesModel.Offer(steps: false, hands: false, everywhere: 0), "taken: music-core refuses another step")

        await sources.undo()
        await model.load(again.draft, on: again.id)
        XCTAssertEqual(model.spots.first?.occurrence.state, "open", "undone by drafts.undo")

        let hand = await sources.takeHand("right", at: spot)
        XCTAssertTrue(hand, sources.status ?? "")
        await sources.undo()
        let left = await sources.leave(spot)
        XCTAssertTrue(left, sources.status ?? "")
        await model.load(again.draft, on: again.id)
        XCTAssertEqual(model.spots.first?.occurrence.state, "left")

        model.hideNumbers(true)
        XCTAssertTrue(model.markers(UIText.current).isEmpty, "«Скрыть номера»: practice on the draft")
        XCTAssertNil(model.pick(spot.key, at: nil))
        XCTAssertNil(model.step(1))
        XCTAssertFalse(model.stepping, "hidden: the phrase's ‹ › come back")
    }

    /// A draft's map over a live music-core (v1.1 step 7): a variant on the shelf put into the place, made its base, each
    /// with its toast undoing it (`drafts.undo`, a change of structure while the piece is open); the seam of two places with
    /// the same key, meter and tempo shows no diamond.
    func testTheMapPutsAVariantMakesItTheBaseAndUndoes() async throws {
        let (workspace, _) = try await sourced()
        let sources = workspace.sources
        let first = await sources.change("drafts.add", ["bars": ["first": 1, "last": 4], "now": "2026-11-20T10:00:00Z"])
        XCTAssertNotNil(first, sources.status ?? "")
        let draft = try XCTUnwrap(sources.layers.drafts.first)
        let added = [
            ["bars": ["first": 5, "last": 8], "draft": draft.id, "drop": "place", "now": "2026-11-20T10:01:00Z"],
            ["bars": ["first": 1, "last": 4], "part": "right", "draft": draft.id, "drop": "shelf", "now": "2026-11-20T10:02:00Z"],
        ]
        for fields in added {
            let answer = await sources.change("drafts.add", fields)
            XCTAssertNotNil(answer, sources.status ?? "")
        }
        var view = try await draftView(draft, sources)
        let shelved = try XCTUnwrap(view.draft?.shelf.first, "on the shelf: «Полка · 1»")
        let place = try XCTUnwrap(view.draft?.places.first)

        let screen = ScoreWorkspace(piece: view, viewing: "view only")
        await screen.score.seamsModel.load(view.draft, on: view.id)
        XCTAssertEqual(screen.score.seamsModel.seams.count, 1, "one seam between the two places")
        XCTAssertTrue(screen.score.placeMarkers.filter { $0["seam"] != nil }.isEmpty, "nothing differs there: no diamond")

        let put = await sources.put(shelved.id, label: shelved.label, into: place.id, of: draft.id)
        XCTAssertTrue(put, sources.status ?? "")
        guard case .draftStep(let undone)? = sources.toast?.undo else { return XCTFail("its toast undoes the step") }
        XCTAssertEqual(undone, draft.id)
        view = try await draftView(draft, sources)
        let placed = try XCTUnwrap(view.draft?.places.first)
        XCTAssertEqual(placed.variants.map(\.id), [place.variants[0].id, shelved.id])
        XCTAssertEqual(view.draft?.shelf, [])

        let variant = try XCTUnwrap(placed.variants.last)
        let based = await sources.makeBase(variant, of: placed, in: draft.id)
        XCTAssertTrue(based, sources.status ?? "")
        view = try await draftView(draft, sources)
        XCTAssertEqual(view.draft?.places.first?.variants.first { $0.base }?.id, shelved.id, "the new base")

        await sources.undo()
        view = try await draftView(draft, sources)
        XCTAssertEqual(view.draft?.places.first?.variants.first { $0.base }?.id, place.variants[0].id, "undone: the old base again")
        // The toast went with the first Undo; the put before it is undone as the next toast would.
        let again = await sources.change("drafts.undo", ["draft": draft.id])
        XCTAssertNotNil(again, sources.status ?? "")
        view = try await draftView(draft, sources)
        XCTAssertEqual(view.draft?.shelf.map(\.id), [shelved.id], "undone: back on the shelf")
    }

    /// A second tap while a step is on its way (v1.4, i-3 robustness): one step of a draft at a time, so two «Поставить…»
    /// sent together put the variant once, push one step to undo, and the one not sent is not reported refused.
    func testAStepOnItsWayHoldsASecondOne() async throws {
        let (workspace, _) = try await sourced()
        let sources = workspace.sources
        let added = await sources.change("drafts.add", ["bars": ["first": 1, "last": 4], "now": "2026-11-20T10:00:00Z"])
        XCTAssertNotNil(added, sources.status ?? "")
        let draft = try XCTUnwrap(sources.layers.drafts.first)
        let shelf: [String: Any] = ["bars": ["first": 5, "last": 8], "draft": draft.id, "drop": "shelf", "now": "2026-11-20T10:01:00Z"]
        let shelvedNow = await sources.change("drafts.add", shelf)
        XCTAssertNotNil(shelvedNow, sources.status ?? "")
        let before = try await draftView(draft, sources)
        let shelved = try XCTUnwrap(before.draft?.shelf.first)
        let place = try XCTUnwrap(before.draft?.places.first)

        let first = Task { await sources.put(shelved.id, label: shelved.label, into: place.id, of: draft.id) }
        for _ in 0..<1000 where !sources.stepping { await Task.yield() }
        XCTAssertTrue(sources.stepping, "the first step is on its way")
        let second = await sources.put(shelved.id, label: shelved.label, into: nil, of: draft.id)
        XCTAssertFalse(second, "a second tap sends nothing while it is")
        XCTAssertFalse(sources.refused(second), "and no card says it was refused")
        XCTAssertNil(sources.status)
        let sent = await first.value
        XCTAssertTrue(sent, sources.status ?? "")
        XCTAssertFalse(sources.stepping)
        XCTAssertTrue(sources.refused(false), "once answered, a step not taken is music-core's refusal")
        let after = try await draftView(draft, sources)
        XCTAssertEqual(after.draft?.shelf, [], "put once")
        XCTAssertEqual(after.draft?.places.flatMap(\.variants).filter { $0.id == shelved.id }.count, 1)

        await sources.undo()
        let undone = try await draftView(draft, sources)
        XCTAssertEqual(undone.draft?.shelf.map(\.id), [shelved.id], "one Undo takes the one step back")
        XCTAssertEqual(undone.draft?.places.map { $0.variants.map(\.id) }, before.draft?.places.map { $0.variants.map(\.id) })
    }

    /// The card offers only what music-core takes: an open occurrence every step, a hand only over bars with notes (an
    /// inserted bar not yet put in has none), one taken or left nothing; «Взять везде · N» counts the open ones. Its words,
    /// and the place «↻ Место» loops.
    func testTheCardOffersOnlyTheStepsMusicCoreTakes() throws {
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

    /// On a view only to be shown (Notes or a draft over the piece) the selection menu offers no Note, Bookmark, Insights or
    /// More, which music-core refuses there; elsewhere all of them, Insights only over notes.
    func testAViewOnlyMenuOffersOnlyWhatWorksThere() {
        XCTAssertEqual(SelectionActions.offered(viewOnly: true, notes: true, guitar: false), [])
        XCTAssertEqual(SelectionActions.offered(viewOnly: false, notes: true, guitar: false), [.note, .bookmark, .insights, .more])
        XCTAssertEqual(SelectionActions.offered(viewOnly: false, notes: false, guitar: false), [.note, .bookmark, .more])
    }

    /// Another piece's draft (v1.2, collage, the plan's answer 5): only a new place at the end or the shelf, whatever this
    /// piece's same music; the draft named, its file sent by the controller; chosen, it stays as the part changes.
    func testAnotherPiecesDraftTakesANewPlaceOrTheShelf() throws {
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

    /// The collage over a live music-core (v1.2, the plan's answer 5): piece A's project file in the folder, with a draft,
    /// is listed for piece B by its library title; a fragment of B goes into A's draft as a new place at the end, A's file
    /// written as music-core answered it, while B, its sources and its file stay as they were, and the toast tells it. A
    /// file that cannot be written stays as it was and says so; A's file while A is open here is refused.
    func testAFragmentGoesIntoAnotherPiecesDraftAndOnlyItsFileChanges() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        let (a, pieceA) = try await sourced()
        let made = await a.sources.change("drafts.add", ["bars": ["first": 1, "last": 4], "now": "2026-11-20T10:00:00Z"])
        XCTAssertNotNil(made, a.sources.status ?? "")
        let draft = try XCTUnwrap(a.sources.layers.drafts.first)
        let fileA = folder.appendingPathComponent("Elise A.motiff.json")
        try await ProjectFiles.save(piece: pieceA.id, to: fileA)
        MusicCore.close(piece: pieceA.id)
        opened.removeAll { $0 == pieceA.id }

        let (b, pieceB) = try await sourced()
        let fileB = folder.appendingPathComponent("Elise B.motiff.json")
        try await ProjectFiles.save(piece: pieceB.id, to: fileB)
        await b.sources.load(piece: pieceB.id, file: fileB)
        let listed = await OtherPieceDrafts.list(in: folder, except: fileB, project: b.sources.projectId, language: "en")
        XCTAssertEqual(listed.map(\.file.lastPathComponent), ["Elise A.motiff.json"], "B's own file, with no draft, is not listed")
        let other = try XCTUnwrap(listed.first)
        let readA = await PieceSummary.read(fileA)
        let summaryA = try XCTUnwrap(readA)
        XCTAssertEqual(other.title, summaryA.shownTitle(else: "Elise A"), "the title the library line shows")
        XCTAssertEqual(other.drafts.map(\.id), [draft.id])
        XCTAssertEqual(other.drafts.first?.places, 1)
        let none = await OtherPieceDrafts.list(in: folder, except: nil, project: summaryA.id, language: "en")
        XCTAssertTrue(none.isEmpty, "a file of the open piece's project is never listed")

        let savedB = try Data(contentsOf: fileB)
        let stateB = await MusicCore.run { MusicCore.call(piece: pieceB.id, "project.save", #"{"now": "2026-11-20T12:00:00Z"}"#) }
        let into = DraftChoice.Elsewhere(file: other.file, draft: draft.id, name: draft.name, piece: other.title)
        let added = await b.sources.addToDraft(DraftChoice(part: "all", into: .elsewhere(into), way: DraftChoice.Way(drop: .place)), span: 0..<1440, from: pieceB.id)
        XCTAssertTrue(added, b.sources.status ?? "")
        XCTAssertEqual(b.sources.addedElsewhere?.draft, into, "its toast tells it, with «Открыть»")
        XCTAssertNil(b.sources.toast, "nothing of B's to undo")
        XCTAssertTrue(b.sources.layers.drafts.isEmpty, "B has no draft")
        XCTAssertEqual(try Data(contentsOf: fileB), savedB, "B's file is not saved again")
        let stateAfter = await MusicCore.run { MusicCore.call(piece: pieceB.id, "project.save", #"{"now": "2026-11-20T12:00:00Z"}"#) }
        XCTAssertEqual(stateAfter, stateB, "B as it was")
        let again = await OtherPieceDrafts.list(in: folder, except: fileB, project: b.sources.projectId, language: "en")
        XCTAssertEqual(again.first?.drafts.first?.places, 2, "A's draft has a new place at the end, in its file")

        // A file in a folder that cannot be written stays as it was, and the sheet says so.
        let locked = folder.appendingPathComponent("locked", isDirectory: true)
        try FileManager.default.createDirectory(at: locked, withIntermediateDirectories: true)
        let lockedFile = locked.appendingPathComponent("Elise A.motiff.json")
        try FileManager.default.copyItem(at: fileA, to: lockedFile)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: locked.path)
        addTeardownBlock { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: locked.path) }
        let unlocked = try Data(contentsOf: lockedFile)
        b.sources.addedElsewhere = nil
        let lockedInto = DraftChoice.Elsewhere(file: lockedFile, draft: draft.id, name: draft.name, piece: other.title)
        let unwritten = await b.sources.addToDraft(DraftChoice(part: "all", into: .elsewhere(lockedInto), way: DraftChoice.Way(drop: .shelf)), span: 0..<1440, from: pieceB.id)
        XCTAssertFalse(unwritten)
        XCTAssertEqual(b.sources.status, UIText.current.format("drafts.elsewhereUnwritten", draft.name, other.title))
        XCTAssertNil(b.sources.addedElsewhere)
        XCTAssertEqual(try Data(contentsOf: lockedFile), unlocked, "the file as it was")

        // A open here to work on: music-core refuses its file, which stays as it was.
        let openA = try await OpenPiece.open(fileName: fileA.lastPathComponent, data: Data(contentsOf: fileA), language: "en").get()
        opened.append(openA.id)
        let keptA = try Data(contentsOf: fileA)
        let refused = await b.sources.addToDraft(DraftChoice(part: "all", into: .elsewhere(into), way: DraftChoice.Way(drop: .shelf)), span: 0..<1440, from: pieceB.id)
        XCTAssertFalse(refused, "A is open here")
        XCTAssertNotNil(b.sources.status)
        XCTAssertNil(b.sources.addedElsewhere)
        XCTAssertEqual(try Data(contentsOf: fileA), keptA)
    }

    /// The draft opened to be shown, closed when the test ends.
    private func draftView(_ draft: SourceLayers.Draft, _ sources: SourcesController) async throws -> OpenPiece {
        let opening = await sources.openDraft(draft)
        let shown = try XCTUnwrap(opening, sources.status ?? "")
        opened.append(shown.id)
        return shown
    }

    /// The kit's piece open in music-core, with its sources read.
    private func sourced() async throws -> (ScoreWorkspace, OpenPiece) {
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        opened.append(piece.id)
        let workspace = ScoreWorkspace(piece: piece)
        await workspace.sources.load(piece: piece.id, file: nil)
        return (workspace, piece)
    }
}
