import XCTest

@testable import MotiffLab

/// The labels of приёмы on the screens (kit «Полка», «Метки приёмов»; canvas T-01…T-05; brief 4.11.10, 4.11.11,
/// 6.8.2 item 10): a sign's words and a name's length (PolkaLabelWords), the chips «Метка приёма» offers
/// (PolkaLabelPicker), what `labels.edit` is asked and what the page is given to draw, where a sign's menu stands,
/// when a label's walk holds the place (PolkaLabelWalk), the catalogue's pieces (LabelCatalogue), and the library's
/// list of a label's places: its groups, the two ticked, the label shown.
@MainActor
final class PolkaLabelRulesTests: XCTestCase {
    private func ref(_ project: String, _ onset: Int, _ end: Int, at: String = "2026-12-14T09:00:00.0000000+00:00") -> LabelPlaceRef {
        LabelPlaceRef(project: project, onset: onset, end: end, at: at)
    }

    private func entry(_ name: String, _ onset: Int = 0, _ end: Int = 1920) throws -> PlaceLabelEntry {
        try XCTUnwrap(PlaceLabelEntry(["onset": onset, "end": end, "name": name, "at": "2026-12-14T09:00:00Z"] as [String: Any]))
    }

    // MARK: - The words

    /// Two labels of a place are joined by a dot; from the third on they are counted, «+1».
    func testASignShowsTwoNamesAndCountsTheRest() {
        XCTAssertEqual(PolkaLabelWords.sign(["перелёт левой"]), "перелёт левой")
        XCTAssertEqual(PolkaLabelWords.sign(["перелёт левой", "сексты"]), "перелёт левой · сексты")
        XCTAssertEqual(PolkaLabelWords.sign(["перелёт левой", "сексты", "трель"]), "перелёт левой · сексты +1")
        XCTAssertEqual(PolkaLabelWords.sign(["а", "б", "в", "г"]), "а · б +2")
        XCTAssertEqual(PolkaLabelWords.sign([]), "")
    }

    /// The field takes a name of `nameLimit` characters and no more.
    func testANameIsCutAtTheLimit() {
        let long = String(repeating: "ё", count: PolkaLabelWords.nameLimit + 5)
        XCTAssertEqual(PolkaLabelWords.limited(long).count, PolkaLabelWords.nameLimit)
        XCTAssertEqual(PolkaLabelWords.limited("сексты"), "сексты")
        XCTAssertEqual(PolkaLabelWords.nameLimit, 40)
    }

    /// «отмечено 14 дек.»: the day and the short month of music-core's date, with or without fractions of a second,
    /// in the interface's language; nothing for words that are no date.
    func testTheDayALabelWasPutIsReadFromMusicCoresDate() throws {
        let utc = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let russian = try XCTUnwrap(PolkaLabelWords.day("2026-12-14T09:00:00.0000000+00:00", language: "ru", zone: utc))
        XCTAssertTrue(russian.hasPrefix("14 дек"), russian)
        let english = try XCTUnwrap(PolkaLabelWords.day("2026-12-14T09:00:00Z", language: "en", zone: utc))
        XCTAssertTrue(english.contains("14") && english.contains("Dec"), english)
        XCTAssertNil(PolkaLabelWords.day("вчера", language: "ru", zone: utc))
    }

    // MARK: - «Метка приёма»

    /// The popover's chips: the place's own labels first, in their order, then the names last used that are not on
    /// it, no more than `recentShown`.
    func testThePickerOffersThePlacesLabelsThenTheNamesLastUsed() {
        XCTAssertEqual(PolkaLabelPicker.offered(on: ["сексты"], recent: ["трель", "сексты", "перелёт левой"]),
                       ["сексты", "трель", "перелёт левой"])
        let many = (1...12).map { "метка \($0)" }
        let offered = PolkaLabelPicker.offered(on: ["своя"], recent: many)
        XCTAssertEqual(offered.count, 1 + PolkaLabelPicker.recentShown)
        XCTAssertEqual(offered.first, "своя")
        XCTAssertEqual(offered.last, "метка \(PolkaLabelPicker.recentShown)")
        XCTAssertEqual(PolkaLabelPicker.offered(on: [], recent: []), [])
    }

    /// A chip puts a label on the place with when (for the names last used) or takes it off: what `labels.edit` is asked.
    func testAChipAsksMusicCoreToPutOrTakeOffTheLabel() throws {
        let put = PolkaPieceLabelsModel.labelOn("сексты", 1920..<3840, now: Date(timeIntervalSince1970: 0))
        let added = try XCTUnwrap(put["add"] as? [String: Any])
        XCTAssertEqual(added["name"] as? String, "сексты")
        XCTAssertEqual(added["place"] as? [String: Int], ["onset": 1920, "end": 3840])
        XCTAssertEqual(put["now"] as? String, "1970-01-01T00:00:00Z")
        let taken = PolkaPieceLabelsModel.labelOff("сексты", 1920..<3840)
        let removed = try XCTUnwrap(taken["remove"] as? [String: Any])
        XCTAssertEqual(removed["name"] as? String, "сексты")
        XCTAssertEqual(removed["place"] as? [String: Int], ["onset": 1920, "end": 3840])
        XCTAssertNil(taken["now"])
    }

    // MARK: - music-core's answers

    /// A piece's labelled places are read with their bars, the phrase's name and their labels in order; the place
    /// with exactly a span has the labels, any other none.
    func testAPiecesLabelledPlacesAreReadByTheirSpan() throws {
        let answer = #"{"places": [{"onset": 1920, "end": 3840, "firstBar": 2, "lastBar": 2, "address": "2.", "addressSpoken": "такт 2", "name": "тема", "#
            + #""labels": [{"name": "сексты", "at": "2026-12-14T09:00:00Z"}, {"name": "трель", "at": "2026-12-15T09:00:00Z"}], "draft": false}, "#
            + #"{"onset": 5760, "end": 7680, "firstBar": null, "lastBar": null, "address": null, "addressSpoken": null, "name": null, "#
            + #""labels": [{"name": "сексты", "at": "2026-12-16T09:00:00Z"}], "draft": true}], "#
            + #""state": [{"onset": 1920, "end": 3840, "name": "сексты", "at": "2026-12-14T09:00:00Z"}]}"#
        let read = try XCTUnwrap(PieceLabelsAnswer.read(answer, of: "labels"))
        XCTAssertEqual(read.labels.names(at: 1920..<3840), ["сексты", "трель"])
        XCTAssertEqual(read.labels.names(at: 1920..<3841), [], "another span is another place")
        XCTAssertEqual(read.labels.names(at: nil), [])
        XCTAssertEqual(read.labels.place(at: 1920..<3840)?.bars, 2...2)
        XCTAssertEqual(read.labels.place(at: 1920..<3840)?.name, "тема")
        XCTAssertEqual(read.labels.place(at: 1920..<3840)?.address, "2.")
        XCTAssertEqual(read.labels.place(at: 1920..<3840)?.addressSpoken, "такт 2")
        XCTAssertNil(read.labels.place(at: 5760..<7680)?.bars, "bars not known")
        XCTAssertNil(read.labels.place(at: 5760..<7680)?.address)
        XCTAssertEqual(read.labels.place(at: 5760..<7680)?.draft, true)
        XCTAssertEqual(read.state.map(\.name), ["сексты"])
        XCTAssertTrue(read.previous.isEmpty)
        XCTAssertNil(PieceLabelsAnswer.read(#"{"error": "badRequest", "message": "нет"}"#, of: "labels.edit"))
    }

    /// A sign as the page takes it: its place in ticks, its words and what a screen reader says.
    func testASignIsGivenToThePageWithItsPlaceAndWords() {
        let fields = ScoreLabelMark(place: 1920..<3840, text: "сексты", spoken: "Метка: сексты, такт 2").fields
        XCTAssertEqual(fields["onset"] as? Double, 1920)
        XCTAssertEqual(fields["end"] as? Double, 3840)
        XCTAssertEqual(fields["text"] as? String, "сексты")
        XCTAssertEqual(fields["label"] as? String, "Метка: сексты, такт 2")
        XCTAssertNil(fields["sign"], "the page places it")
        let led = ScoreLabelMark(place: 1920..<3840, text: "сексты", spoken: "", sign: LabelSign(tick: 2400, above: -150)).fields
        XCTAssertEqual(led["sign"] as? [String: Int], ["tick": 2400, "above": -150])
    }

    // MARK: - The sign's menu

    /// The menu opens sideways from its sign, at the sign's right; with no room there, at its left; and it stays
    /// inside the notes' room, top and bottom.
    func testTheMenuStandsBesideItsSignInsideTheRoom() {
        let room = CGSize(width: 1000, height: 700)
        let size = CGSize(width: 340, height: 200)
        let right = PolkaPieceLabelMenu.origin(sign: CGRect(x: 100, y: 300, width: 120, height: 44), size: size, room: room, gap: 8)
        XCTAssertEqual(right.x, 228)
        XCTAssertEqual(right.y, 300)
        let left = PolkaPieceLabelMenu.origin(sign: CGRect(x: 800, y: 300, width: 120, height: 44), size: size, room: room, gap: 8)
        XCTAssertEqual(left.x, 800 - 8 - 340, "no room at the right: at the left of the sign")
        let low = PolkaPieceLabelMenu.origin(sign: CGRect(x: 100, y: 650, width: 120, height: 44), size: size, room: room, gap: 8)
        XCTAssertLessThanOrEqual(low.y + size.height, room.height, "never under the room's bottom")
        let high = PolkaPieceLabelMenu.origin(sign: CGRect(x: 100, y: -30, width: 120, height: 44), size: size, room: room, gap: 8)
        XCTAssertGreaterThanOrEqual(high.y, 0, "never over the room's top")
    }

    // MARK: - VoiceOver

    /// A labelled place in view is an element of its own over its sign, where the page drew it on the sheet and the
    /// scroll and the zoom have it now; a place whose sign is out of view, or not drawn, has none. Its named actions are
    /// the menu's: «Все места «…»» where the list can open, and «Снять метку».
    func testALabelledPlaceIsAnElementWithItsMenusActions() throws {
        func place(_ onset: Int, _ end: Int, _ names: [String]) -> String {
            let labels = names.map { #"{"name": "\#($0)", "at": "2026-12-14T09:00:00Z"}"# }.joined(separator: ", ")
            return #"{"onset": \#(onset), "end": \#(end), "firstBar": null, "lastBar": null, "name": null, "labels": [\#(labels)], "draft": false}"#
        }
        let answer = #"{"places": [\#(place(1920, 3840, ["сексты", "трель"])), \#(place(1920, 5760, ["сексты"])), \#(place(9600, 11520, ["трель"])), \#(place(13440, 15360, ["трель"]))], "state": []}"#
        let read = try XCTUnwrap(PieceLabelsAnswer.read(answer, of: "labels")).labels
        let spots = [LabelSpot(place: 1920..<3840, target: CGRect(x: 300, y: 900, width: 90, height: 44)),
                     LabelSpot(place: 1920..<5760, target: CGRect(x: 400, y: 900, width: 60, height: 44)),
                     LabelSpot(place: 9600..<11520, target: CGRect(x: 100, y: 2400, width: 44, height: 44))]
        let spoken = PolkaPieceLabelElements.spoken(read.places, spots: spots, room: CGRect(x: 0, y: 0, width: 1000, height: 700),
                                                    inView: { $0.offsetBy(dx: 0, dy: -800) })
        XCTAssertEqual(spoken.map(\.frame), [CGRect(x: 300, y: 100, width: 90, height: 44), CGRect(x: 400, y: 100, width: 60, height: 44)])
        XCTAssertEqual(spoken.map(\.place.names), [["сексты", "трель"], ["сексты"]], "a sign out of view and one not drawn have no element")

        let russian = UIText(language: "ru")
        let several = PolkaPieceLabelElements.actions(["сексты", "трель"], lists: true, russian)
        XCTAssertEqual(several.map(\.title), ["Все места «сексты»", "Все места «трель»", "Перенести", "Снять метку «сексты»", "Снять метку «трель»"])
        XCTAssertEqual(several.map(\.action), [.all("сексты"), .all("трель"), .move, .remove("сексты"), .remove("трель")])
        let one = PolkaPieceLabelElements.actions(["сексты"], lists: false, russian)
        XCTAssertEqual(one.map(\.title), ["Перенести", "Снять метку с этого места"], "with no way to the library's list, only what the screen can do")
    }

    /// The signs' model keeps where the page drew the signs last, for those elements.
    @MainActor
    func testTheSignsModelKeepsWhereThePageDrewThem() {
        let signs = LabelSignsModel()
        let spot = LabelSpot(place: 1920..<3840, target: CGRect(x: 300, y: 900, width: 90, height: 44))
        XCTAssertTrue(signs.took(.labelSpots([spot])))
        XCTAssertEqual(signs.spots, [spot])
        XCTAssertTrue(signs.took(.labelSpots([])))
        XCTAssertEqual(signs.spots, [], "the labels are gone, and their places with them")
        XCTAssertFalse(signs.took(.blank), "another event is not the signs'")
    }

    // MARK: - Moving

    /// What the page tells of a label led is what `labels.edit` is asked: to other bars, or its sign within its own.
    func testALabelLedIsAskedOfMusicCore() throws {
        guard case .labelMoved(let away)? = PageEvent.events(in: ["labelMoved": ["onset": 240, "end": 1680, "to": ["onset": 3120, "end": 4560]]]).first,
              case .labelMoved(let within)? = PageEvent.events(in: ["labelMoved": ["onset": 240, "end": 1680, "sign": ["tick": 480, "above": 250]]]).first
        else { return XCTFail("both are told") }
        XCTAssertEqual(away, LabelMoved(place: 240..<1680, way: .to(3120..<4560)))
        let asked = try XCTUnwrap(away.fields["move"] as? [String: Any])
        XCTAssertEqual(asked["place"] as? [String: Int], ["onset": 240, "end": 1680])
        XCTAssertEqual(asked["to"] as? [String: Int], ["onset": 3120, "end": 4560])
        XCTAssertEqual((within.fields["move"] as? [String: Any])?["sign"] as? [String: Int], ["tick": 480, "above": 250])
        XCTAssertTrue(PageEvent.events(in: ["labelMoved": ["onset": 240, "end": 1680]]).isEmpty, "a word that went nowhere")
    }

    /// «Перенести» asks until the new place is told, or the place has no label any more.
    @MainActor
    func testANewPlaceIsAskedForUntilItIsTold() {
        let signs = LabelSignsModel()
        var told: [LabelMoved] = []
        signs.moved = { told.append($0) }
        signs.show([ScoreLabelMark(place: 240..<1680, text: "трель", spoken: "")])
        signs.ask(240..<1680)
        XCTAssertEqual(signs.moving, 240..<1680)
        let there = LabelMoved(place: 240..<1680, way: .to(3120..<4560))
        XCTAssertTrue(signs.took(.labelMoved(there)))
        XCTAssertNil(signs.moving)
        XCTAssertEqual(told, [there])
        signs.ask(240..<1680)
        signs.show([])
        XCTAssertNil(signs.moving, "its labels are gone")
    }

    // MARK: - Walking a label

    /// The walk holds only while the screen's place is exactly the walk's place: then the strip offers the walk's
    /// ways on and the piece keeps neither the place it was left at nor the phrase to go on from. A place the
    /// musician makes is theirs.
    func testAWalkHoldsOnlyItsOwnPlace() {
        let walk = PolkaLabelWalk(label: "сексты", order: .pieces, place: ref("a", 1920, 3840))
        XCTAssertTrue(walk.holds(1920..<3840))
        XCTAssertFalse(walk.holds(1920..<5760))
        XCTAssertFalse(walk.holds(0..<1920))
        XCTAssertFalse(walk.holds(nil))
    }

    /// Two places side by side are walked from the chosen one; either way a piece opened from a label arrives at a place.
    func testAPairArrivesAtItsChosenPlace() {
        var pair = PolkaLabelPair(label: "сексты", order: .date, places: [ref("a", 0, 1920), ref("b", 3840, 5760)], chosen: 0)
        XCTAssertEqual(PolkaLabelArrival.pair(pair).walk, PolkaLabelWalk(label: "сексты", order: .date, place: ref("a", 0, 1920)))
        pair.chosen = 1
        XCTAssertEqual(PolkaLabelArrival.pair(pair).walk.place, ref("b", 3840, 5760))
        let walk = PolkaLabelWalk(label: "сексты", order: .pieces, place: ref("a", 0, 1920))
        XCTAssertEqual(PolkaLabelArrival.walk(walk).walk, walk)
    }

    // MARK: - The catalogue

    /// The catalogue is worked out from the library's pieces in their order, each with what its file keeps, or what
    /// it has on the screen; a piece with no label is left out.
    func testTheCataloguesPiecesAreTheLibrarysWithTheirLabels() throws {
        let first = URL(fileURLWithPath: "/tmp/first.motiff.json")
        let second = URL(fileURLWithPath: "/tmp/second.motiff.json")
        let third = URL(fileURLWithPath: "/tmp/third.motiff.json")
        let onScreen = [try entry("трель"), try entry("сексты", 1920, 3840)]
        let pieces = LabelCatalogue.pieces([first, second, third], summaries: [:], edited: [second: onScreen, third: []])
        XCTAssertEqual(pieces, [LabelledPiece(project: second.path, labels: onScreen)])
        XCTAssertEqual(LabelCatalogue.key(first), "/tmp/first.motiff.json")
        let fields = try XCTUnwrap(pieces.first?.fields)
        XCTAssertEqual(fields["project"] as? String, second.path)
        XCTAssertEqual((fields["labels"] as? [[String: Any]])?.compactMap { $0["name"] as? String }, ["трель", "сексты"])
    }

    // MARK: - The library's list

    /// The label shown is the one chosen while there is such a label; else the first, the one on most places.
    func testTheLabelShownIsTheChosenOneOrTheFirst() throws {
        let answer = #"{"labels": [{"name": "сексты", "places": 3}, {"name": "трель", "places": 1}], "recent": ["трель", "сексты"]}"#
        let labels = try XCTUnwrap(FacadeAnswer.decode(LabelsAnswer.self, answer, of: "library.labels")).labels
        XCTAssertEqual(PolkaLibraryLabels.shown("трель", in: labels)?.name, "трель")
        XCTAssertEqual(PolkaLibraryLabels.shown("ушла", in: labels)?.name, "сексты")
        XCTAssertEqual(PolkaLibraryLabels.shown(nil, in: labels)?.places, 3)
        XCTAssertNil(PolkaLibraryLabels.shown("трель", in: []))
    }

    /// Places that follow one another in one piece stand under its title once; by date a piece may come again.
    func testThePlacesStandUnderTheirPiecesInRuns() {
        let places = [ref("a", 0, 1920), ref("a", 3840, 5760), ref("b", 0, 1920), ref("a", 7680, 9600)]
        let groups = PolkaLibraryLabelPlaces.groups(places)
        XCTAssertEqual(groups.map(\.project), ["a", "b", "a"])
        XCTAssertEqual(groups.map(\.places.count), [2, 1, 1])
        XCTAssertEqual(Set(groups.map(\.id)).count, 3, "each run is told apart")
        XCTAssertTrue(PolkaLibraryLabelPlaces.groups([]).isEmpty)
    }

    /// «Выбрать два места рядом»: a touch ticks a place or unticks it, and a third is not ticked.
    func testNoMoreThanTwoPlacesAreTicked() {
        let one = ref("a", 0, 1920), two = ref("b", 0, 1920), three = ref("b", 3840, 5760)
        XCTAssertEqual(PolkaLibraryLabelPlaces.ticking(one, in: []), [one])
        XCTAssertEqual(PolkaLibraryLabelPlaces.ticking(two, in: [one]), [one, two])
        XCTAssertEqual(PolkaLibraryLabelPlaces.ticking(three, in: [one, two]), [one, two])
        XCTAssertEqual(PolkaLibraryLabelPlaces.ticking(one, in: [one, two]), [two])
    }

    /// A label renamed or deleted is told with its way back; a step taken back, or one not made, has none.
    func testALabelsEditIsToldWithItsWayBack() {
        let text = UIText(language: "ru")
        let step = LabelFiles.Step(files: [])
        XCTAssertEqual(PolkaLibraryNotice(.labelRenamed(step), text).undo, .labels(step))
        XCTAssertEqual(PolkaLibraryNotice(.labelDeleted(step), text).undo, .labels(step))
        XCTAssertNil(PolkaLibraryNotice(.labelsBack, text).undo)
        let kept = PolkaLibraryNotice(.labelsKept("Файл изменился"), text)
        XCTAssertNil(kept.undo)
        XCTAssertEqual(kept.detail, "Файл изменился")
    }
}
