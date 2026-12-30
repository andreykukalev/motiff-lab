import Combine
import SwiftUI
import XCTest
@testable import MotiffLab

/// The sound that goes on under the library (kit rules, «Открытая пьеса»: «уход в библиотеку звук не прерывает»;
/// PolkaLibrarySound): a piece that sounds stays open under the library until it is silent or its screen is asked back; a
/// silent one is left as before.
@MainActor
final class PolkaLibrarySoundTests: XCTestCase {
    private final class Screen: PolkaLibrarySounding {
        let piece: OpenPiece
        let playing = CurrentValueSubject<Bool, Never>(false)
        var coveredByLibrary = false
        var soundChanges: AnyPublisher<Bool, Never> { playing.eraseToAnyPublisher() }

        init(_ piece: OpenPiece) { self.piece = piece }

        func covered(byLibrary: Bool) { coveredByLibrary = byLibrary }
        func pause() { playing.send(false) }
    }

    private func screen() async throws -> Screen {
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        addTeardownBlock { _ = await MusicCore.run { MusicCore.close(piece: piece.id) } }
        return Screen(piece)
    }

    func testASilentPieceIsLeft() async throws {
        let sound = PolkaLibrarySound()
        let screen = try await screen()
        sound.follow(screen)
        XCTAssertFalse(sound.stays(screen.piece))
        XCTAssertNil(sound.behind)
        XCTAssertFalse(screen.coveredByLibrary)
    }

    func testASoundingPieceStaysUnderTheLibraryUntilItIsPaused() async throws {
        let sound = PolkaLibrarySound()
        var ended = 0
        sound.ended = { _ in ended += 1 }
        let screen = try await screen()
        sound.follow(screen)
        screen.playing.send(true)
        XCTAssertTrue(sound.stays(screen.piece))
        XCTAssertEqual(sound.behind, screen.piece.id)
        XCTAssertTrue(screen.coveredByLibrary)
        sound.pause()
        XCTAssertNil(sound.behind)
        XCTAssertEqual(ended, 1, "then it is left as any other")
    }

    func testAPieceAskedBackSoundsOnOnItsScreen() async throws {
        let sound = PolkaLibrarySound()
        var ended = 0
        sound.ended = { _ in ended += 1 }
        let screen = try await screen()
        sound.follow(screen)
        screen.playing.send(true)
        XCTAssertTrue(sound.stays(screen.piece))
        sound.comeBack()
        XCTAssertNil(sound.behind)
        XCTAssertFalse(screen.coveredByLibrary)
        XCTAssertTrue(screen.playing.value)
        sound.pause()
        XCTAssertEqual(ended, 0, "paused on its own screen it stays there")
    }

    func testAnotherPieceOpenedTakesItsPlace() async throws {
        let sound = PolkaLibrarySound()
        let first = try await screen(), second = try await screen()
        sound.follow(first)
        first.playing.send(true)
        XCTAssertTrue(sound.stays(first.piece))
        sound.follow(second)
        XCTAssertNil(sound.behind)
        XCTAssertFalse(sound.stays(first.piece), "the piece closed no longer counts")
    }

    /// A piece closed without its sound telling that it stopped, or replaced by one that has none (a PDF), no longer
    /// sounds under the library, and a late stop of it closes nothing.
    func testAPieceNoLongerOpenIsLetGo() async throws {
        for replaced in [false, true] {
            let sound = PolkaLibrarySound()
            var ended = 0
            sound.ended = { _ in ended += 1 }
            let first = try await screen(), next = try await screen()
            sound.follow(first)
            first.playing.send(true)
            XCTAssertTrue(sound.stays(first.piece))
            XCTAssertTrue(sound.holds(first.piece))
            XCTAssertFalse(sound.holds(next.piece))
            sound.opened(replaced ? next.piece : nil)
            XCTAssertNil(sound.behind)
            first.playing.send(false)
            XCTAssertEqual(ended, 0)
        }
    }

    /// The next piece's screen may come before the root hears of the change: its sound stays followed.
    func testTheNextPiecesSoundIsKeptAsTheOneBeforeIsLetGo() async throws {
        let sound = PolkaLibrarySound()
        let first = try await screen(), next = try await screen()
        sound.follow(first)
        first.playing.send(true)
        XCTAssertTrue(sound.stays(first.piece))
        sound.follow(next)
        sound.opened(next.piece)
        next.playing.send(true)
        XCTAssertTrue(sound.stays(next.piece))
    }

    /// A pause tells which piece ended, so another one open meanwhile is not closed.
    func testThePieceThatEndedIsNamed() async throws {
        let sound = PolkaLibrarySound()
        var ended: [Int32] = []
        sound.ended = { ended.append($0) }
        let screen = try await screen()
        sound.follow(screen)
        screen.playing.send(true)
        XCTAssertTrue(sound.stays(screen.piece))
        sound.pause()
        XCTAssertEqual(ended, [screen.piece.id])
    }

    /// The strip shows while no row of the open piece is in view, and the row that comes counts before the one that goes.
    func testTheOpenPiecesRowIsInViewWhileAnyOfItsRowsIs() {
        let row = PolkaLibraryOpenRow()
        let old = UUID(), new = UUID()
        XCTAssertFalse(row.inView)
        row.tell(old, inView: true)
        row.tell(new, inView: true)
        row.tell(old, inView: false)
        XCTAssertTrue(row.inView)
        row.tell(new, inView: false)
        XCTAssertFalse(row.inView)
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
            let followed = await settled { sound.follows(opened) }
            XCTAssertEqual(followed, !overThePiece)
            window.isHidden = true
            window.rootViewController = nil
        }
    }
}
