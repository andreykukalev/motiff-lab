import XCTest

@testable import MotiffLab

/// «Сыграть сразу» and «Играть по аккордам» (PolkaPlayNow; brief 4.7.6, 4.7.9; canvas VP-14, B-113, B-112): what music-core offers of a place, what the
/// player is asked to sound of it, the line taken for it, and what ends it.
@MainActor
final class PolkaPlayNowTests: XCTestCase {
    private let text = UIText(language: "ru")

    private func fields(_ sound: PlayerSound) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: Data(try XCTUnwrap(sound.request).utf8)) as? [String: Any])
    }

    // MARK: - What is asked and sounds

    func testTheKeptAnswerDecodes() throws {
        let kept = try XCTUnwrap(FacadeAnswerFixturesTests.answers("now", call: "playback.now").first)
        let answer = try XCTUnwrap(FacadeAnswer.decode(PlayNowAnswer.self, kept.text, of: "playback.now"))
        XCTAssertEqual(answer.place, .init(onset: 0, end: 3840, section: false, name: ""))
        XCTAssertEqual(answer.chords.map(\.symbol), ["Am", "E"])
        XCTAssertEqual(answer.basses.map(\.kind), PlayNowAnswer.Bass.Kind.allCases)
        XCTAssertTrue(answer.basses.allSatisfy { $0.mei.contains("<staffDef") })
        XCTAssertEqual(answer.melody.bars, 0...2)
    }

    func testTheirSectionIsAskedForByTheCursorAlone() {
        XCTAssertNil(PlayNowAnswer.fields(0..<960, cursor: nil, semitones: 0, language: "ru")["at"], "a place the musician chose stays")
        let taken = PlayNowAnswer.fields(0..<960, cursor: 480, semitones: 2, language: "ru")
        XCTAssertEqual(taken["at"] as? Int, 480)
        XCTAssertEqual(taken["semitones"] as? Int, 2)
    }

    func testThePlayerAsksForThePartInPlaceOfTheHands() throws {
        let bass = try fields(PlayerSound(hands: .left, now: .bass(.octave, 0..<3840), semitones: 2))
        XCTAssertEqual(bass["of"] as? String, "now")
        XCTAssertEqual(bass["bass"] as? String, "octave")
        XCTAssertEqual(bass["span"] as? [String: Int], ["onset": 0, "end": 3840])
        XCTAssertEqual(bass["semitones"] as? Int, 2)
        XCTAssertNil(bass["hands"])
        XCTAssertNil(try fields(PlayerSound(now: .chords(0..<960)))["bass"])
        XCTAssertEqual(try fields(PlayerSound(hands: .left, now: .melody))["hands"] as? String, "right")
        XCTAssertFalse(PlayerSound(now: .melody).whole, "no listening to the place as it is written")
    }

    /// With the switch on the app plays the melody and the musician the bass or the chords; off, or with hands that cannot be told apart, those sound.
    func testWhoPlaysTheMelody() {
        func sound(_ part: PolkaPlayNow.Part, together: Bool, apart: Bool = true) -> PlayNowSound? {
            PolkaPlayNow.sound(of: part, bass: .fifth, together: together, apart: apart, over: 0..<960)
        }
        XCTAssertEqual(sound(.bass, together: true), .melody)
        XCTAssertEqual(sound(.bass, together: false), .bass(.fifth, 0..<960))
        XCTAssertEqual(sound(.chords, together: false), .chords(0..<960))
        XCTAssertEqual(sound(.chords, together: true, apart: false), .chords(0..<960))
        XCTAssertEqual(sound(.melody, together: false), .melody)
        XCTAssertNil(sound(.melody, together: false, apart: false), "the piece's own notes")
    }

    func testTheWordsOfTheChords() {
        XCTAssertEqual((1...3).map { text[PolkaPlayNowPanel.guess($0)] },
                       ["Похоже, место держится на одном аккорде", "Похоже, место держится на двух аккордах", "Похоже, место держится на этих аккордах"])
        XCTAssertEqual([.tonic, .dominant, .subdominant].compactMap(PolkaByChordsPanel.does).map { text[$0] }, ["дом", "напряжение", "в стороне"])
        XCTAssertNil(PolkaByChordsPanel.does(.none), "not read surely: no word")
    }

    // MARK: - With a piece

    /// An open piece with a panel of «Сыграть сразу» open and its first bar taken as the tools take a line.
    private func opened(_ screen: PolkaPlayNow.Screen = .cards) async throws -> (kit: OpenedKitSession, now: PolkaPlayNow) {
        let kit = try await OpenedKitSession.open()
        let now = kit.session.offers.playNow
        let place = kit.units[0]
        await kit.session.score.select(request: ScoreController.spanRequest(place.onset, place.end), step: false, byTool: true)
        now.show(screen)
        await until { now.place != nil }
        return (kit, now)
    }

    func testAPartGoesRoundAndThePlayersOwnSoundComesBackAsItStops() async throws {
        let (kit, now) = try await opened()
        defer { kit.close() }
        let player = kit.session.player
        now.play(together: false)
        now.press(.melody)
        await until { player.state == .playing }
        XCTAssertEqual(now.part, .melody)
        XCTAssertTrue(player.cycle)
        XCTAssertEqual(player.selection, now.place?.offers.melody.ticks)
        XCTAssertEqual(now.place?.chosen.onset, kit.units[0].onset, "the panel's place stays the line")
        now.press(.melody)
        await until { player.state == .stopped && now.part == nil }
        XCTAssertNil(now.part)
        XCTAssertNil(player.sound.now)
    }

    func testThePanelClosedStopsItsPart() async throws {
        let (kit, now) = try await opened()
        defer { kit.close() }
        now.press(.melody)
        await until { kit.session.player.state == .playing }
        now.show(nil)
        await until { kit.session.player.state == .stopped }
        XCTAssertEqual(kit.session.player.state, .stopped)
        XCTAssertNil(now.part)
    }

    func testAPauseKeepsThePartWhilePlayingByTheChords() async throws {
        let (kit, now) = try await opened(.chords)
        defer { kit.close() }
        let player = kit.session.player
        now.press(.chords)
        await until { player.state == .playing }
        kit.session.stopSound()
        await until { player.state == .stopped }
        XCTAssertEqual(now.part, .chords)
        await until { kit.session.tools.chords.offered }
        kit.session.tools.chords.set(true)
        await until { now.part == nil }
        XCTAssertNil(now.part)
        XCTAssertNil(player.sound.now, "the round sounds in its place")
        now.play(together: false)
        XCTAssertEqual(now.part, .chords, "the panel's switch asks for the harmony again")
        XCTAssertFalse(kit.session.tools.chords.on)
    }

    /// Test 75: another bar touched takes another line, and the whole piece stays.
    func testABarTouchedTakesItsOwnPlaceAndStopsTheSound() async throws {
        let (kit, now) = try await opened()
        defer { kit.close() }
        let player = kit.session.player
        now.press(.melody)
        await until { player.state == .playing }
        let other = kit.units[1]
        now.touched(other.onset)
        await until { player.state == .stopped && player.tick == other.onset }
        XCTAssertEqual(player.tick, other.onset)
        XCTAssertNil(now.part)
    }

    /// The place goes to bars whose chords are not read surely and back: the panel's harmony goes on.
    func testTheHarmonyGoesOnPastAPlaceWithoutSureChords() async throws {
        let (kit, now) = try await opened(.chords)
        defer { kit.close() }
        let (player, sure) = (kit.session.player, try XCTUnwrap(now.place?.ticks))
        now.play(together: false)
        await until { player.sound.now == .chords(sure) }
        func take(_ ticks: Range<Double>) async {
            await kit.session.score.select(request: ScoreController.spanRequest(ticks.lowerBound, ticks.upperBound), step: false, byTool: true)
            await until { now.place?.ticks == ticks }
        }
        await take(0..<960)
        XCTAssertEqual(now.place?.offers.basses, [])
        XCTAssertEqual(now.part, .chords)
        XCTAssertNil(player.sound.now)
        await take(sure)
        XCTAssertEqual(player.sound.now, .chords(sure))
    }

    /// E-now-9: the chords and the basses are read from what is written, so none are offered or sound where a try stands, put in under the open panel too.
    func testWhereATryStandsOnlyTheMelodyIsOffered() async throws {
        let (kit, now) = try await opened(.chords)
        defer { kit.close() }
        let session = kit.session, standing = session.tools.drafts.standing
        let ticks = try XCTUnwrap(now.place?.ticks)
        now.play(together: false)
        await until { session.player.sound.now == .chords(ticks) }
        try await putTry(in: session)
        await until { now.place?.offers.basses.isEmpty == true }
        XCTAssertEqual(now.place?.offers.chords, [])
        XCTAssertNil(session.player.sound.now)
        XCTAssertEqual(now.place?.theirs, false, "the line stays the app's, taken for the tools")

        standing.takeOut(try XCTUnwrap(standing.tries.first))
        await until { now.place?.offers.basses.isEmpty == false }
        XCTAssertEqual(session.player.sound.now, .chords(ticks))
    }

    /// «Вернуть написанное» stands over the melody's card: the melody goes on, and the panel's place is the same.
    func testWhatIsWrittenComesBackUnderTheMelody() async throws {
        let (kit, now) = try await opened()
        defer { kit.close() }
        let session = kit.session, standing = session.tools.drafts.standing
        let ticks = try XCTUnwrap(now.place?.ticks)
        try await putTry(in: session)
        await until { now.place?.offers.basses.isEmpty == true }
        now.press(.melody)
        await until { session.player.state == .playing }
        standing.takeOut(try XCTUnwrap(standing.tries.first))
        await until { now.place?.offers.basses.isEmpty == false }
        XCTAssertEqual(now.place?.offers.basses.count, PlayNowAnswer.Bass.Kind.allCases.count)
        XCTAssertEqual(now.place?.ticks, ticks)
        XCTAssertEqual(now.part, .melody)
    }

    /// A try over the first bars, an octave up, stands in the piece.
    private func putTry(in session: PolkaPieceSession) async throws {
        let sources = SourcesController(piece: session.piece.id, file: nil)
        let added = await sources.change(.draftsAdd, ["bars": ["first": 1, "last": 2], "now": SourcesController.now()])
        let draft = try XCTUnwrap(added?["draft"] as? String), place = try XCTUnwrap(added?["place"] as? String)
        let tried = await sources.change(.draftsTry, ["draft": draft, "place": place, "octave": 1, "now": SourcesController.now()])
        _ = await sources.change(.draftsPutIn, ["draft": draft, "place": place, "variant": try XCTUnwrap(tried?["variant"] as? String), "now": SourcesController.now()])
        await session.tools.drafts.standing.read()
    }

    /// Their own place is left as a bar outside it is touched, and the place taken is the touched bar's, not the one the cursor was in.
    func testABarOutsideTheirPlaceTakesThePlaceAtTheTouch() async throws {
        let (kit, now) = try await opened()
        defer { kit.close() }
        let (score, first, other) = (kit.session.score, kit.units[0], kit.units[1])
        await score.select(request: ScoreController.spanRequest(first.onset, first.end))
        await until { now.place?.theirs == true }
        now.touched(other.onset)
        await until { now.place?.theirs == false }
        XCTAssertEqual(now.place?.ticks, other.onset..<other.end)
        XCTAssertNil(score.selectionModel.chosen)
    }
}
