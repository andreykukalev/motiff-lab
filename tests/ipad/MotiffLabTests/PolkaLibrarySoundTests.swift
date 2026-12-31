import Combine
import SwiftUI
import XCTest
@testable import MotiffLab

/// The open piece under the library (behavior.md, part 11: «Выход в библиотеку не стирает шаги отмены»; kit rules, «Открытая пьеса»: «уход в
/// библиотеку звук не прерывает»; PolkaLibrarySound): its screen stays as it is, sounding or not, until it is asked back or another
/// piece takes its place.
@MainActor
final class PolkaLibrarySoundTests: XCTestCase {
    private final class Screen: PolkaLibrarySounding {
        let piece: OpenPiece
        let playing = CurrentValueSubject<Bool, Never>(false)
        private(set) var stood: [PolkaPieceStand] = []
        private(set) var sleeps = 0
        var soundChanges: AnyPublisher<Bool, Never> { playing.eraseToAnyPublisher() }

        init(_ id: Int32) { piece = OpenPiece(id: id, title: "Nocturne", pages: [], timemap: "") }

        func stands(_ now: PolkaPieceStand) {
            stood.append(now)
            if now == .aside { playing.send(false) }
        }

        func sleep() { sleeps += 1 }
        func pause() { playing.send(false) }
    }

    private let sound = PolkaLibrarySound()
    private let first = Screen(9_300_001), second = Screen(9_300_002)
    private var ended: [Int32] = []

    override func setUp() async throws {
        ended = []
        sound.ended = { [weak self] in self?.ended.append($0) }
    }

    func testASilentPieceStaysUnderTheLibraryToo() {
        sound.follow(first)
        XCTAssertTrue(sound.goesUnder(first.piece))
        XCTAssertTrue(sound.holds(first.piece))
        XCTAssertFalse(sound.isHeard, "the strip says «Открыта», not «Звучит»")
        sound.comeBack()
        XCTAssertFalse(sound.holds(first.piece))
        XCTAssertEqual(first.stood, [.underLibrary, .shown])
        XCTAssertFalse(sound.goesUnder(second.piece), "a piece whose screen never came has nothing to keep")
    }

    func testASoundingPieceGoesOnAndPausedInTheStripItStays() {
        sound.follow(first)
        first.playing.send(true)
        XCTAssertTrue(sound.goesUnder(first.piece))
        XCTAssertTrue(sound.isHeard)
        XCTAssertEqual(first.playing.value, true)
        sound.pause()
        XCTAssertFalse(sound.isHeard)
        XCTAssertTrue(sound.holds(first.piece), "as it was, in silence")
        XCTAssertEqual(ended, [first.piece.id])
    }

    func testAPieceAskedBackSoundsOnOnItsScreen() {
        sound.follow(first)
        first.playing.send(true)
        XCTAssertTrue(sound.goesUnder(first.piece))
        sound.comeBack()
        XCTAssertNil(sound.behind)
        XCTAssertTrue(first.playing.value)
        sound.pause()
        XCTAssertEqual(ended, [], "paused on its own screen")
    }

    /// Somebody else wrote its file meanwhile: the root opens it anew, and the screen under the library does not show again.
    func testAPieceThatMayNotComeBackStaysUnder() {
        sound.follow(first)
        XCTAssertTrue(sound.goesUnder(first.piece))
        sound.mayComeBack = { false }
        sound.comeBack()
        XCTAssertTrue(sound.holds(first.piece))
        XCTAssertEqual(first.stood, [.underLibrary])
    }

    /// To another piece and back: the first's sound stops where it is and does not start by itself, and its screen is followed again.
    func testFromPieceToPieceAndBack() {
        sound.follow(first)
        first.playing.send(true)
        sound.goesAside()
        XCTAssertFalse(first.playing.value)
        sound.follow(second)
        sound.opened(second.piece)
        XCTAssertTrue(second.stood.isEmpty, "it has just appeared")
        sound.goesAside()
        sound.opened(first.piece)
        XCTAssertEqual(first.stood, [.aside, .shown])
        XCTAssertEqual(second.stood, [.aside])
        XCTAssertFalse(first.playing.value)
        first.playing.send(true)
        XCTAssertTrue(sound.goesUnder(first.piece))
        XCTAssertTrue(sound.isHeard, "followed again")
    }

    /// Another piece opened from the library while the first sounds under it: the first stands aside, and its silence wakes it no more.
    func testAPieceSoundingUnderTheLibraryGoesAsideForGood() async {
        sound.follow(first)
        first.playing.send(true)
        XCTAssertTrue(sound.goesUnder(first.piece))
        XCTAssertNil(sound.seen)
        sound.goesAside()
        XCTAssertFalse(sound.isHeard)
        let turned = expectation(description: "the main queue's next turn")
        DispatchQueue.main.async { turned.fulfill() }
        await fulfillment(of: [turned], timeout: 2)
        XCTAssertEqual(first.stood, [.underLibrary, .aside])
        XCTAssertEqual(ended, [])
        sound.opened(second.piece)
        sound.opened(first.piece)
        XCTAssertEqual(first.stood.last, .shown)
        XCTAssertEqual(sound.seen, first.piece.id)
    }

    /// A piece closed without its sound telling that it stopped, or replaced by one that has none, no longer sounds under the library, and
    /// a late stop of it tells nothing.
    func testAPieceNoLongerOpenIsLetGo() {
        for next in [nil, second.piece] {
            sound.follow(first)
            first.playing.send(true)
            XCTAssertTrue(sound.goesUnder(first.piece))
            sound.opened(next)
            XCTAssertNil(sound.behind)
            XCTAssertFalse(sound.isHeard)
            first.playing.send(false)
            XCTAssertEqual(ended, [])
        }
    }

    /// Of the pieces aside the ones left last keep their pages drawn; all give them back when iPadOS wants its memory.
    func testThePagesOfTheLastLeftStayDrawn() {
        let screens = [first, second, Screen(9_300_003)]
        screens.forEach(sound.screens.add)
        sound.screens.sleep(screens.map(\.piece))
        XCTAssertEqual(screens.map(\.sleeps), [1, 0, 0])
        sound.screens.sleep(screens.map(\.piece), awake: 0)
        XCTAssertEqual(screens.map(\.sleeps), [2, 1, 1])
    }

    /// The strip with the way back to the notes stands as long as a piece is open, sounding or not (Andrei, 31.12).
    func testTheStripStandsWhileThePieceIsStillToo() {
        let entry = LibraryEntry(url: URL(fileURLWithPath: "/library/A.motiff.json"), title: "A", composer: nil, tags: [], modified: .now)
        for sounding in [false, true] {
            let strip = PolkaLibraryOpenBar(entry: entry, sounding: sounding, plaque: nil, narrow: false, text: .of("ru"), pause: {}, show: {})
                .environmentObject(PolkaLibraryFacts(language: "ru"))
            XCTAssertEqual(OfferedSize.of(strip, width: 700).height, PolkaSize.libraryOpenBar, accuracy: 1, "sounding: \(sounding)")
        }
    }
}

/// A recording's screen and the library's hold of its sound (E-polka-library-14; PolkaRecordingUnderLibrary).
@MainActor
final class PolkaRecordingUnderLibraryTests: RecordingSessionTestCase {
    /// A piece that is only its recording hands its sound to the library; a recording shown over its piece's notes or PDF does not.
    func testOnlyAPieceThatIsItsRecordingSoundsUnderTheLibrary() async throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        var opened = try await piece()
        opened.file = nil // No screen of the test writes the file as it goes.
        for overThePiece in [false, true] {
            let sound = PolkaLibrarySound()
            let screen = PolkaRecordingScreen(piece: opened, materials: overThePiece ? PolkaPieceMaterials(piece: opened) : nil, back: {})
            let window = UIWindow(windowScene: scene)
            window.rootViewController = UIHostingController(rootView: screen.environment(\.librarySound, sound))
            window.isHidden = false
            let followed = await settled { sound.screens.screen(of: opened) != nil }
            XCTAssertEqual(followed, !overThePiece)
            window.isHidden = true
            window.rootViewController = nil
        }
    }
}
