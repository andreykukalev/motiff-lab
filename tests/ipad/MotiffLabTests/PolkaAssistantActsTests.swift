import XCTest

@testable import MotiffLab

/// What the assistant does in the open piece by the musician's words (ADR 0045, section 5; canvas B-24e): each action goes
/// from the model's call through music-core (`assistant.call`) to the piece's own models, is told in the app's words and
/// goes back in one step, with the other actions of its question; something the musician changed since keeps all of it. On
/// a session wired as the screen wires it, over the kit's piece with three phrases.
@MainActor
final class PolkaAssistantActsTests: XCTestCase {
    private let beside = PolkaPlacesBeside()
    private var opened: PolkaPieceSession?

    override func tearDown() async throws {
        if let opened {
            opened.player.shutdown()
            _ = MusicCore.close(piece: opened.piece.id)
        }
        opened = nil
        try await super.tearDown()
    }

    private func open() async throws -> (session: PolkaPieceSession, units: [PhraseUnit]) {
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "ru", title: example.title).get()
        KitPiece.markPhrases(of: piece.id)
        let session = PolkaPieceSession(piece: piece)
        opened = session
        session.score.scorePage = RecordingScorePage()
        session.score.show(piece)
        await session.player.load(piece: piece.id)
        session.wire()
        await session.score.selectionModel.loadPhrases(of: piece.id)
        await session.labels.read()
        await until { session.soundWaits == nil }
        session.tools.acts.session = session
        session.tools.acts.beside = beside
        let units = try XCTUnwrap(session.score.selectionModel.phrases?.units)
        XCTAssertEqual(units.count, 3)
        return (session, units)
    }

    /// The model's call `tool` for the question `words`, run in music-core and done in the piece; whether it was done.
    @discardableResult
    private func ask(_ session: PolkaPieceSession, _ tool: String, _ arguments: String = "{}", words: String = "?", question: String = "q1") async throws -> Bool {
        let call = AssistantToolCall(id: "c", name: tool, arguments: try XCTUnwrap(JSONValue.parse(arguments), arguments))
        let answer = await AssistantAsker.run(call, asked: ["wholePiece": .bool(true), "question": .string(words)], place: nil, piece: session.piece.id)
        let act = try XCTUnwrap(AssistantActCall(answer), "\(tool): \(answer.text)")
        return await session.tools.acts.act(act.tool, act.action, for: question)
    }

    private func phrase(_ number: Int) -> String { #"{"bars": null, "phrase": \#(number), "part": null}"# }
    private func bars(_ from: Int, _ to: Int) -> String {
        #"{"bars": {"from": \#(from), "fromBeat": null, "to": \#(to), "toBeat": null}, "phrase": null, "part": null}"#
    }
    private func chosen(_ session: PolkaPieceSession) -> Range<Double>? { session.labels.placeTicks }

    private func tempo(_ session: PolkaPieceSession, _ share: Double) -> SaidWords {
        PolkaTempoWords(session.text, session.player.tempo.reading).said(share)
    }

    // MARK: - Several actions, one step back

    /// «Повторяй Тему по кругу, только медленнее, процентов шестьдесят» (B-24e).
    func testOneRequestSoundsAndGoesBackInOneStep() async throws {
        let (session, units) = try await open()
        let acts = session.tools.acts
        for (tool, arguments) in [("app.choose", #"{"place": \#(phrase(2))}"#), ("app.speed", #"{"beats": null, "percent": 60, "change": null}"#),
                                  ("app.repeat", #"{"on": true}"#), ("app.play", "{}")] {
            let done = try await ask(session, tool, arguments)
            XCTAssertTrue(done, tool)
        }
        XCTAssertEqual(chosen(session), PhrasePlace(unit: units[1]).span)
        XCTAssertEqual(session.player.tempo.share, 0.6)
        XCTAssertTrue(session.player.cycle)
        XCTAssertEqual(session.player.state, .playing)
        let own = PhrasePlace(unit: units[1]), address = own.address(in: session.player.barBeats)
        XCTAssertEqual(address.text, "4.3–8.2", "inside its bars at both ends (Andrei, 23.12)")
        let place = PolkaActPlace(name: PlaceName.of(own, at: address, titled: true, session.text), spokenBars: address.words(session.text))
        XCTAssertEqual(acts.told(for: "q1"), PolkaActWords(text: session.text).line([.setTempo(tempo(session, 0.6))], sounding: .init(place: place, repeats: true)))
        XCTAssertEqual(acts.backs["q1"], .offered)

        await acts.takeBack("q1")
        XCTAssertEqual(acts.backs["q1"], .done)
        await until { session.player.state == .stopped }
        XCTAssertEqual(session.player.state, .stopped)
        XCTAssertNil(chosen(session), "no place was chosen before")
        XCTAssertEqual(session.player.tempo.share, 1.0)
    }

    func testThePlaceBeforeComesBackHoweverManyWereChosen() async throws {
        let (session, units) = try await open()
        await session.score.select(units[0].selectableOnset, units[0].selectableEnd, replaces: true)
        try await ask(session, "app.choose", #"{"place": \#(phrase(2))}"#)
        try await ask(session, "app.choose", #"{"place": \#(bars(5, 6))}"#)
        XCTAssertEqual(session.score.selectionModel.selection?.firstBar, 5)
        XCTAssertEqual(session.score.selectionModel.selection?.lastBar, 6)
        _ = session.tools.acts.told(for: "q1")
        await session.tools.acts.takeBack("q1")
        XCTAssertEqual(session.tools.acts.backs["q1"], .done)
        XCTAssertEqual(chosen(session), PhrasePlace(unit: units[0]).span)
    }

    /// A line a tool took by itself is no place to come back to.
    func testAPlaceChosenOverAToolsLineGoesBackToNone() async throws {
        let (session, units) = try await open()
        let there = await session.offers.line.take()
        XCTAssertTrue(there)
        XCTAssertNotNil(chosen(session))
        try await ask(session, "app.choose", #"{"place": \#(phrase(2))}"#)
        XCTAssertEqual(chosen(session), PhrasePlace(unit: units[1]).span)
        _ = session.tools.acts.told(for: "q1")
        await session.tools.acts.takeBack("q1")
        XCTAssertEqual(session.tools.acts.backs["q1"], .done)
        XCTAssertNil(chosen(session))
    }

    /// The way back leads where it led before the request's places, not to nowhere (E-back-18).
    func testTheWayBackLeadsWhereItLedBefore() async throws {
        let (session, units) = try await open()
        let (first, second) = (PhrasePlace(unit: units[0]), PhrasePlace(unit: units[1]))
        session.phrases.choose(first)
        await until { self.chosen(session) == first.span && session.player.selection == first.span }
        session.phrases.choose(second)
        await until { self.chosen(session) == second.span && session.wayBack.leads?.place?.ticks == first.span }
        try await ask(session, "app.choose", #"{"place": \#(phrase(3))}"#)
        XCTAssertEqual(session.wayBack.leads?.place?.ticks, second.span)
        _ = session.tools.acts.told(for: "q1")
        await session.tools.acts.takeBack("q1")
        XCTAssertEqual(chosen(session), second.span)
        XCTAssertEqual(session.wayBack.leads?.place?.ticks, first.span)
    }

    /// The musician's own change of the same thing since: nothing of the request goes back, and it says so.
    func testAChangeOfTheMusiciansOwnKeepsAllOfIt() async throws {
        let (session, units) = try await open()
        try await ask(session, "app.choose", #"{"place": \#(phrase(1))}"#)
        try await ask(session, "app.speed", #"{"beats": null, "percent": 60, "change": null}"#)
        _ = session.tools.acts.told(for: "q1")
        session.player.tempo.share = 0.8
        await session.tools.acts.takeBack("q1")
        XCTAssertEqual(session.tools.acts.backs["q1"], .refused)
        XCTAssertEqual(session.player.tempo.share, 0.8)
        XCTAssertEqual(chosen(session), PhrasePlace(unit: units[0]).span, "nor does the place, which stood untouched")
    }

    /// What the actions themselves move is no change of the musician's: a new place and «Повтор» take the cursor along.
    func testTheCursorAnActionMovesKeepsNothingFromGoingBack() async throws {
        let (session, units) = try await open()
        let acts = session.tools.acts
        let requests: [[(String, String)]] = [
            [("app.play", "{}"), ("app.stop", "{}"), ("app.choose", #"{"place": \#(phrase(2))}"#), ("app.play", "{}")],
            [("app.goTo", #"{"place": \#(phrase(3))}"#), ("app.choose", #"{"place": \#(phrase(2))}"#), ("app.play", "{}")],
        ]
        for (number, request) in requests.enumerated() {
            for (tool, arguments) in request {
                let done = try await ask(session, tool, arguments, question: "q\(number)")
                XCTAssertTrue(done, "\(number): \(tool)")
            }
            _ = acts.told(for: "q\(number)")
            await acts.takeBack("q\(number)")
            XCTAssertEqual(acts.backs["q\(number)"], .done, "request \(number)")
            XCTAssertNil(chosen(session))
            await until { session.player.state == .stopped }
        }

        await session.score.select(units[1].selectableOnset, units[1].selectableEnd, replaces: true)
        session.player.apply(.cycle)
        XCTAssertFalse(session.player.cycle)
        for (tool, arguments) in [("app.goTo", #"{"place": \#(bars(6, 6))}"#), ("app.repeat", #"{"on": true}"#),
                                  ("app.play", "{}")] {
            try await ask(session, tool, arguments, question: "q9")
        }
        _ = acts.told(for: "q9")
        await acts.takeBack("q9")
        XCTAssertEqual(acts.backs["q9"], .done)
        XCTAssertFalse(session.player.cycle)

        // The musician plays after «Включи повтор»: the repeat is still what it was left.
        await until { session.player.state == .stopped }
        session.player.apply(.place(0))
        await until { session.player.tick < 1 }
        try await ask(session, "app.repeat", #"{"on": true}"#, question: "q10")
        _ = acts.told(for: "q10")
        session.play()
        await until { session.player.state == .playing && session.player.tick > units[1].onset + 10 }
        session.stopSound()
        await until { session.player.state == .stopped }
        await acts.takeBack("q10")
        XCTAssertEqual(acts.backs["q10"], .done)
        XCTAssertFalse(session.player.cycle)
    }

    // MARK: - Each action

    func testTheSpeedStepsFromWhatItIsAndStopsAtItsEnds() async throws {
        let (session, _) = try await open()
        session.player.tempo.share = 0.9
        let slower = try await ask(session, "app.speed", #"{"beats": null, "percent": null, "change": -10}"#)
        XCTAssertTrue(slower)
        XCTAssertEqual(session.player.tempo.share, 0.8)
        session.player.tempo.share = 1.2
        let faster = try await ask(session, "app.speed", #"{"beats": null, "percent": null, "change": 20}"#, question: "q2")
        XCTAssertTrue(faster, "as far as it goes")
        XCTAssertEqual(session.player.tempo.share, 1.25)
        let more = try await ask(session, "app.speed", #"{"beats": null, "percent": null, "change": 20}"#, question: "q3")
        XCTAssertFalse(more)
        XCTAssertEqual(session.tools.acts.told(for: "q3")?.shown, "Темп остался \(tempo(session, 1.25).shown): быстрее нельзя.")
        XCTAssertNil(session.tools.acts.backs["q3"], "nothing changed, nothing to take back")
    }

    /// «Сыграй ♪ = 90»: a number of beats, the piece's own exactly, and one past the limits held at them.
    func testTheTempoIsSetToANumberOfBeats() async throws {
        let (session, _) = try await open()
        let reading = try XCTUnwrap(session.player.tempo.reading)
        let own = reading.heard()
        for (beats, share) in [(own / 2, Double(own / 2) / reading.beatsPerMinute), (own, 1), (own * 2, 1.25)] {
            let done = try await ask(session, "app.speed", #"{"beats": \#(beats), "percent": null, "change": null}"#)
            XCTAssertTrue(done, "\(beats)")
            XCTAssertEqual(session.player.tempo.share, share, "\(beats)")
        }
    }

    func testTheRepeatNeedsAPlace() async throws {
        let (session, _) = try await open()
        let without = try await ask(session, "app.repeat", #"{"on": true}"#)
        XCTAssertFalse(without)
        XCTAssertEqual(session.tools.acts.told(for: "q1")?.shown, "Повтор остался как был: место не выбрано.")
        try await ask(session, "app.choose", #"{"place": \#(phrase(1))}"#, question: "q2")
        try await ask(session, "app.repeat", #"{"on": false}"#, question: "q3")
        XCTAssertFalse(session.player.cycle)
        _ = session.tools.acts.told(for: "q3")
        await session.tools.acts.takeBack("q3")
        XCTAssertTrue(session.player.cycle)
        XCTAssertNotNil(chosen(session), "the place is another question's")
    }

    func testOneHandIsHeardAndBothAgain() async throws {
        let (session, _) = try await open()
        XCTAssertTrue(session.player.handsHeld.canSeparate, "the kit's piece has two staves")
        try await ask(session, "app.hands", #"{"hand": "right"}"#)
        XCTAssertEqual(session.player.sound.hands, .right)
        XCTAssertEqual(session.tools.acts.told(for: "q1")?.shown, "Звучание: правая рука.")
        await session.tools.acts.takeBack("q1")
        XCTAssertEqual(session.player.sound.hands, .both)
    }

    func testStoppingWhatIsSilentSaysSo() async throws {
        let (session, _) = try await open()
        let stopped = try await ask(session, "app.stop")
        XCTAssertFalse(stopped)
        XCTAssertEqual(session.tools.acts.told(for: "q1")?.shown, "Останавливать нечего: ничего не звучит.")
    }

    func testTwoPhrasesStandSideBySideInThePiecesOrder() async throws {
        let (session, units) = try await open()
        let places = [PhrasePlace(unit: units[0]), PhrasePlace(unit: units[2])]
        try await ask(session, "app.sideBySide", #"{"one": \#(phrase(3)), "other": \#(phrase(1))}"#)
        XCTAssertEqual(beside.shown, .phrases(places))
        XCTAssertEqual(session.tools.acts.told(for: "q1")?.shown, "Фразы 1 и 3 рядом.")
        try await ask(session, "app.goTo", #"{"place": \#(phrase(2))}"#, question: "q2")
        XCTAssertNil(beside.shown, "the notes show again, to be shown a place in")
        XCTAssertNil(chosen(session), "and the place is not chosen")
        _ = session.tools.acts.told(for: "q2")
        await session.tools.acts.takeBack("q2")
        XCTAssertEqual(beside.shown, .phrases(places))
    }

    /// Over the whole piece, which gives way to the notes, what plays stops as by the × (E-whole-10); a Play of the same
    /// answer starts it, and «Вернуть как было» brings both back.
    func testLeavingTheWholePieceStopsTheSound() async throws {
        let (session, _) = try await open()
        beside.showWhole(in: session)
        session.play()
        await until { session.player.state == .playing }
        try await ask(session, "app.goTo", #"{"place": \#(phrase(2))}"#)
        XCTAssertNil(beside.shown)
        XCTAssertEqual(session.player.state, .stopped)
        _ = session.tools.acts.told(for: "q1")
        await session.tools.acts.takeBack("q1")
        XCTAssertEqual(beside.shown, .whole)
        await until { session.player.state == .playing }
        XCTAssertEqual(session.player.state, .playing)

        try await ask(session, "app.choose", #"{"place": \#(phrase(3))}"#, question: "q2")
        XCTAssertEqual(session.player.state, .stopped)
        try await ask(session, "app.play", question: "q2")
        XCTAssertEqual(session.player.state, .playing)

        beside.showWhole(in: session)
        try await ask(session, "app.sideBySide", #"{"one": \#(phrase(1)), "other": \#(phrase(3))}"#, question: "q3")
        XCTAssertEqual(session.player.state, .stopped)
    }

    func testTheCursorGoesToAPlaceAndBack() async throws {
        let (session, units) = try await open()
        try await ask(session, "app.goTo", #"{"place": \#(phrase(3))}"#)
        XCTAssertEqual(session.player.tick, units[2].onset, accuracy: 1)
        _ = session.tools.acts.told(for: "q1")
        await session.tools.acts.takeBack("q1")
        XCTAssertEqual(session.tools.acts.backs["q1"], .done)
        await until { session.player.tick < 1 }
        XCTAssertEqual(session.player.tick, 0, accuracy: 1)
    }

    func testALabelIsPutOnThePlaceNamedAndTakenBack() async throws {
        let (session, units) = try await open()
        let span = PhrasePlace(unit: units[1]).span
        try await ask(session, "mark.label", #"{"place": \#(phrase(2)), "name": "сексты"}"#, words: "Поставь метку «сексты» на фразу 2")
        XCTAssertEqual(session.labels.places.names(at: span), ["сексты"])
        XCTAssertNil(chosen(session), "the chosen place stays as it was")
        // The model reads the labels as they are now, from the context music-core writes (ADR 0045, section 2).
        let context = await AssistantAsker.context(piece: session.piece.id, asked: ["wholePiece": .bool(true)], place: nil)
        let call = try XCTUnwrap(AssistantActCall(XCTUnwrap(JSONValue.parse(#"{"tool": "mark.label", "kind": "mark", "ok": true, "action": {}}"#))))
        let part = try XCTUnwrap(call.result(done: true, context: context, language: "ru")["labels"])
        XCTAssertEqual(part["items"]?.items.count, 1)
        XCTAssertTrue(part.text.contains("сексты"))
        _ = session.tools.acts.told(for: "q1")
        await session.tools.acts.takeBack("q1")
        XCTAssertEqual(session.tools.acts.backs["q1"], .done)
        XCTAssertEqual(session.labels.places.names(at: span), [])
    }

    func testABoundaryIsSetWhereItWasNamedAndTakenBack() async throws {
        let (session, units) = try await open()
        let model = session.score.selectionModel
        let before = model.phrases?.state.ends
        let bar = units[2].lastBar + 3
        try await ask(session, "mark.boundary", #"{"bar": \#(bar), "beat": null, "side": "before"}"#, words: "Поставь границу фразы перед тактом \(bar)")
        XCTAssertEqual(model.phrases?.units.count, 4)
        let context = await AssistantAsker.context(piece: session.piece.id, asked: ["wholePiece": .bool(true)], place: nil)
        let call = try XCTUnwrap(AssistantActCall(XCTUnwrap(JSONValue.parse(#"{"tool": "mark.boundary", "kind": "mark", "ok": true, "action": {}}"#))))
        XCTAssertEqual(call.result(done: true, context: context, language: "ru")["phrases"]?["items"]?.items.count, 4)
        XCTAssertEqual(session.tools.acts.told(for: "q1")?.shown, "Граница фразы: \(bar).")
        XCTAssertEqual(session.tools.acts.told(for: "q1")?.spoken, "Граница фразы: такт \(bar).")
        await session.tools.acts.takeBack("q1")
        XCTAssertEqual(session.tools.acts.backs["q1"], .done)
        XCTAssertEqual(model.phrases?.state.ends, before)
    }

    // MARK: - When nothing may happen

    func testUnderARecordingNothingHappens() async throws {
        let (session, _) = try await open()
        session.coverNotes(.recording)
        let done = try await ask(session, "app.choose", #"{"place": \#(phrase(1))}"#)
        XCTAssertFalse(done)
        XCTAssertNil(chosen(session))
        XCTAssertEqual(session.tools.acts.told(for: "q1")?.shown, "Ничего не изменилось: открыта запись, а не ноты.")
    }

    /// The answer goes on with its panel closed (E-assistant-15), so its action may come as the musician records.
    func testNothingIsPlayedOverATakeBeingRecorded() async throws {
        WalkMicrophone.asked = PretendedMicrophone()
        defer { WalkMicrophone.asked = nil }
        let (session, _) = try await open()
        let refused = await session.tools.takes.run.start()
        XCTAssertNil(refused)
        let played = try await ask(session, "app.play")
        XCTAssertFalse(played)
        XCTAssertNotNil(session.tools.takes.recordingSince, "the take goes on")
        XCTAssertNotEqual(session.player.state, .playing)
        XCTAssertEqual(session.tools.acts.told(for: "q1")?.shown, "Сыграть не получилось.")
        session.tools.takes.leave()
    }

    /// Over the piece's PDF (PS-12) the assistant does as over the notes, and the notes show again for what only they show or sound.
    func testOverThePdfTheNotesComeBackForAPlaceAndNotForTheSpeed() async throws {
        let (session, _) = try await open()
        session.coverNotes(.pdf)
        var back = 0
        session.tools.acts.toNotes = { back += 1 }
        let slower = try await ask(session, "app.speed", #"{"beats": null, "percent": 70, "change": null}"#)
        XCTAssertTrue(slower)
        XCTAssertEqual(back, 0)
        let chose = try await ask(session, "app.choose", #"{"place": \#(phrase(1))}"#)
        XCTAssertTrue(chose)
        XCTAssertEqual(back, 1)
        try await ask(session, "app.choose", #"{"place": \#(phrase(1))}"#)
        XCTAssertEqual(back, 2, "chosen already, it is still seen in the notes alone")
        let went = try await ask(session, "app.goTo", #"{"place": \#(phrase(2))}"#)
        XCTAssertTrue(went)
        XCTAssertEqual(back, 3, "the bars gone to")
        PolkaPieceAssistant(session).show(BarSpan(bars: 1...2))
        XCTAssertEqual(back, 4, "the bars of an answer touched")
        XCTAssertEqual(session.score.ringed.count, 1, "ringed in the notes that come back")
        XCTAssertTrue(PolkaPlayAct().seenInNotes, "a PDF is never played")
        PolkaPieceAssistant(session).hear("a", AssistantAnswer.Place(from: 1, to: 2), against: nil)
        XCTAssertEqual(back, 5, "nor are the bars of an answer heard over it")
        let acts = PolkaActState(session: session, beside: nil)
        let sounds = await acts.putBack([.sound: .sound(true)], cursor: 0)
        XCTAssertTrue(sounds)
        XCTAssertEqual(back, 6, "nor does a sound put back go on over it")
    }

    /// Every tool of music-core that asks something of the app is one the app does, and nothing else is.
    func testTheAppDoesEachActionOfTheCatalogueAndNoOther() async throws {
        let answer = await MusicCore.run { MusicCore.call(piece: 0, "assistant.tools", "{}") }
        let tools = try XCTUnwrap(JSONValue.parse(answer)?["tools"]?.items)
        let acting = tools.filter { ["act", "mark"].contains($0["kind"]?.string) }.compactMap { $0["name"]?.string }
        XCTAssertEqual(Set(acting), Set(PolkaAssistantActs.all.keys))
        XCTAssertFalse(acting.contains { name in ["delete", "remove", "send", "share", "buy", "consent"].contains { name.lowercased().contains($0) } })
    }
}
