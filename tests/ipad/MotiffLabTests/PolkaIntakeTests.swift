import XCTest
@testable import MotiffLab

/// What comes into the library from outside (2.0 stage 2; brief 4.1.13, 4.13.2, 6.5; canvas B-149, B-150;
/// `PolkaIntake`): a file that came is asked where it goes or refused in words, with nothing of it left; the place
/// suggested; a recording added to a piece of the library becomes one more original of that one piece, which shows
/// it; added as a new piece it is a piece of the recording alone; and every refusal has its words in both languages.
@MainActor
final class PolkaIntakeTests: XCTestCase {
    private var folder: URL!
    private var defaults: UserDefaults!

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("library-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defaults = try XCTUnwrap(UserDefaults(suiteName: "PolkaIntakeTests"))
        defaults.removePersistentDomain(forName: "PolkaIntakeTests")
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
        defaults.removePersistentDomain(forName: "PolkaIntakeTests")
    }

    private func library() -> LibraryModel {
        let folder = folder!
        return LibraryModel(language: "en", folder: { folder }, defaults: defaults)
    }

    /// The kit's Für Elise added to the library and open, as a file with notes picked in Files is; closed after the test.
    private func withNotes(_ library: LibraryModel) async throws -> OpenPiece {
        let example = try XCTUnwrap(KitPiece.example)
        let picked = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)-\(example.fileName)")
        try example.data.write(to: picked)
        addTeardownBlock { try? FileManager.default.removeItem(at: picked) }
        await library.open(.success(picked))
        let piece = try XCTUnwrap(library.piece, "the piece with notes opened")
        addTeardownBlock {
            _ = await MusicCore.run { MusicCore.close(piece: piece.id) }
            if let project = piece.own?.id { try? FileManager.default.removeItem(at: OriginalSounds.folder(project: project)) }
        }
        return piece
    }

    /// Waits until the intake asks something, as its dialogs would show it, and has looked at the file.
    private func asked(_ intake: PolkaIntake) async throws -> PolkaIntake.Step {
        for _ in 0..<200 where intake.step == nil || intake.busy { try await Task.sleep(nanoseconds: 20_000_000) }
        return try XCTUnwrap(intake.step, "the intake asks or tells within four seconds")
    }

    /// The pieces made since `before`, removed with their sounds after the test, and the summary of the first.
    private func newPieces(since before: Set<URL>) async throws -> ([URL], PieceSummary) {
        let made = ProjectFiles.list(in: ProjectFiles.folder).map(\.url).filter { !before.contains($0) }
        let project = try XCTUnwrap(made.first, "a piece was made")
        let read = await PieceSummary.read(project)
        let summary = try XCTUnwrap(read)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: project)
            if let id = summary.id { try? FileManager.default.removeItem(at: OriginalSounds.folder(project: id)) }
        }
        return (made, summary)
    }

    private func entry(_ name: String) -> LibraryEntry {
        LibraryEntry(url: URL(fileURLWithPath: "/library/\(name).motiff.json"), project: name, title: name, composer: nil, tags: [],
                     modified: Date(timeIntervalSince1970: 0))
    }

    func testTheRecordingGoesToThePieceOnTheScreenElseTheLastOpenedElseANewPiece() {
        let pieces = [entry("a"), entry("b")]
        let other = URL(fileURLWithPath: "/library/recording-only.motiff.json")
        XCTAssertEqual(PolkaIntake.suggested(among: pieces, open: pieces[1].url, recent: [pieces[0].url]), .piece(pieces[1].url))
        XCTAssertEqual(PolkaIntake.suggested(among: pieces, open: other, recent: [other, pieces[0].url]), .piece(pieces[0].url),
                       "a piece that cannot take a recording is passed over")
        XCTAssertEqual(PolkaIntake.suggested(among: pieces, open: nil, recent: []), .newPiece)
        XCTAssertEqual(PolkaIntake.suggested(among: [], open: other, recent: [other]), .newPiece)
    }

    func testASoundThatCameIsAskedWhereItGoesAndAProtectedOneIsRefusedWithNothingLeft() async throws {
        let intake = PolkaIntake()
        let tone = try intakeTone(2_000, named: "Lesson.wav")
        intake.arrived(tone)
        guard case .choosing(let sound) = try await asked(intake) else { return XCTFail("a sound is asked where it goes") }
        XCTAssertEqual(sound.name, "Lesson.wav")
        XCTAssertEqual(sound.milliseconds, 2_000)
        XCTAssertEqual(sound.origin, .files, "opened where it lies")
        intake.dismiss()
        XCTAssertNil(intake.step)
        XCTAssertTrue(FileManager.default.fileExists(atPath: tone.path), "«Отмена» leaves the musician's file as it is")

        // A bought track shared by another app: iPadOS put a copy in the app's Inbox.
        let inbox = RecordingIntake.documents.appendingPathComponent("Inbox", isDirectory: true)
        let bought = try intakeTone(named: "Autumn-live-\(UUID().uuidString).m4p", in: inbox)
        intake.arrived(bought)
        guard case .refused(let refused) = try await asked(intake) else { return XCTFail("a protected track is refused") }
        XCTAssertEqual(refused.why, .sound(.protected))
        XCTAssertEqual(refused.name, bought.lastPathComponent)
        XCTAssertFalse(FileManager.default.fileExists(atPath: bought.path), "nothing half-made is left")
        XCTAssertNil(intake.landing)
    }

    func testASoundIsAskedWhereItGoesBeforeItsFileIsReadAndCanBeGivenUpMeanwhile() async throws {
        let intake = PolkaIntake()
        let inbox = RecordingIntake.documents.appendingPathComponent("Inbox", isDirectory: true)
        let first = try intakeTone(2_000, named: "First-\(UUID().uuidString).wav", in: inbox)
        intake.arrived(first)
        guard case .choosing(let asked) = intake.step else { return XCTFail("the dialog does not wait for the file") }
        XCTAssertNil(asked.milliseconds, "its length is not known yet")
        XCTAssertEqual(PolkaIntakeWords.detail(of: asked, UIText.of("ru")), "Файл читается… · из другого приложения · копия останется на этом iPad")
        intake.dismiss()
        XCTAssertNil(intake.step, "«Отмена» does not wait for the file either")
        XCTAssertFalse(FileManager.default.fileExists(atPath: first.path), "nothing of it is left")

        // Another file is taken at once, and what was read of the first says nothing of itself later.
        let second = try intakeTone(1_000, named: "Second.wav")
        intake.arrived(second)
        guard case .choosing(let shown) = intake.step else { return XCTFail("the second file is asked about") }
        guard case .choosing(let read) = try await self.asked(intake) else { return XCTFail("the second file is asked about still") }
        XCTAssertEqual(read.url, second)
        XCTAssertEqual(read.milliseconds, 1_000)
        XCTAssertEqual(read.id, shown.id, "the dialog on the screen gets the length, it is not built again")
        intake.dismiss()
    }

    func testAVideoThatCameOpensItsSound() async throws {
        let intake = PolkaIntake()
        let video = try intakeVideo()
        intake.arrived(video)
        guard case .video(let session) = try await asked(intake) else { return XCTFail("a video's sound is shown") }
        XCTAssertEqual(session.video, video)
        intake.refuse(video: session, .noSound)
        guard case .refused(let refused) = intake.step else { return XCTFail("a video with no sound is refused in words") }
        XCTAssertEqual(refused.why, .video(.noSound))
        session.close()
        XCTAssertTrue(FileManager.default.fileExists(atPath: video.path), "the musician's video stays")
    }

    func testAVideoAnotherAppSharedGoesWithItsDialogWhicheverWayItCloses() async throws {
        let inbox = RecordingIntake.documents.appendingPathComponent("Inbox", isDirectory: true)
        let intake = PolkaIntake()
        // «Отмена», and another file that comes meanwhile (looked at, then refused: it is no sound).
        let leaves: [(leave: () -> Void, asks: Bool)] = [({ intake.dismiss() }, false), ({ intake.arrived(URL(fileURLWithPath: "/tmp/elsewhere.pdf")) }, true)]
        for (leave, asks) in leaves {
            let shared = inbox.appendingPathComponent("Concert-\(UUID().uuidString).mp4")
            try FileManager.default.createDirectory(at: inbox, withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: try intakeVideo(), to: shared)
            intake.arrived(shared)
            guard case .video(let session) = try await asked(intake) else { return XCTFail("a video's sound is shown") }
            leave()
            XCTAssertFalse(FileManager.default.fileExists(atPath: shared.path), "the Inbox copy goes as the dialog is left")
            session.close()
            if case .video = intake.step { XCTFail("the video's dialog is left") }
            if asks { _ = try await asked(intake) }
            intake.dismiss()
        }
    }

    func testAFileThatComesWhileAnotherIsLookedAtIsNotTakenAndLeavesNoCopy() async throws {
        let intake = PolkaIntake()
        let first = try intakeTone(2_000, named: "First.wav")
        intake.arrived(first)
        // The check runs on the main actor's next turn: the test holds it, so the second file comes while it is due.
        XCTAssertTrue(intake.busy, "the first file is looked at from the moment it comes")
        let inbox = RecordingIntake.documents.appendingPathComponent("Inbox", isDirectory: true)
        let late = try intakeTone(named: "Late-\(UUID().uuidString).wav", in: inbox)
        intake.arrived(late)
        XCTAssertFalse(FileManager.default.fileExists(atPath: late.path), "no copy is left in the app's Inbox")
        guard case .choosing(let sound) = try await asked(intake) else { return XCTFail("the first file is asked where it goes") }
        XCTAssertEqual(sound.url, first, "only the first file was taken")
        XCTAssertFalse(intake.busy)
        intake.dismiss()
    }

    func testWhatIPadOSLeftInTheInboxGoesButTheFileOfTheDialogOnTheScreen() async throws {
        let intake = PolkaIntake()
        let inbox = RecordingIntake.documents.appendingPathComponent("Inbox", isDirectory: true)
        let left = try intakeTone(named: "Left-\(UUID().uuidString).wav", in: inbox)
        let shared = try intakeTone(named: "Shared-\(UUID().uuidString).wav", in: inbox)
        intake.arrived(shared)
        intake.clearInbox()
        XCTAssertTrue(FileManager.default.fileExists(atPath: left.path), "nothing goes while a file is looked at")
        guard case .choosing = try await asked(intake) else { return XCTFail("the shared file is asked where it goes") }
        intake.clearInbox()
        XCTAssertFalse(FileManager.default.fileExists(atPath: left.path), "a copy no dialog is about goes")
        XCTAssertTrue(FileManager.default.fileExists(atPath: shared.path), "the dialog's file stays")
        intake.dismiss()
        XCTAssertFalse(FileManager.default.fileExists(atPath: shared.path))
    }

    func testARecordingAddedToAPieceIsOneMoreMaterialOfThatPieceWhichShowsIt() async throws {
        let library = library()
        let piece = try await withNotes(library)
        let file = try XCTUnwrap(piece.file)
        let project = try XCTUnwrap(piece.own?.id)
        let intake = PolkaIntake()
        let tone = try intakeTone(named: "Lesson.wav")
        let sound = PolkaIntake.Sound(url: tone, name: "Lesson.wav", milliseconds: 1_000, origin: .files)

        await intake.add(sound, to: .piece(file), in: library)
        XCTAssertNil(intake.step, "added: nothing more is asked")
        let landing = try XCTUnwrap(intake.landing, "the piece opens on the recording")
        XCTAssertEqual(landing.file, file)
        XCTAssertNotNil(OriginalSounds.file(project: project, original: landing.original), "its sound is kept on this iPad")
        XCTAssertEqual(ProjectFiles.list(in: folder).count, 1, "no second piece")
        let read = await PieceSummary.read(file)
        let summary = try XCTUnwrap(read)
        XCTAssertTrue(summary.hasNotes)
        XCTAssertEqual(summary.originals.filter { $0.kind == "audio" }.map(\.id), [landing.original], "written in the piece's file")

        let materials = PolkaPieceMaterials(piece: piece)
        await materials.read()
        materials.show(recording: landing.original)
        XCTAssertEqual(materials.shown, landing.original)
        intake.landed()
        XCTAssertNil(intake.landing)
    }

    func testARecordingAddedAsANewPieceIsAPieceOfTheRecordingAlone() async throws {
        let before = Set(ProjectFiles.list(in: ProjectFiles.folder).map(\.url))
        let library = library()
        let intake = PolkaIntake()
        let tone = try intakeTone(named: "By ear \(UUID().uuidString.prefix(8)).wav")
        await intake.add(PolkaIntake.Sound(url: tone, name: tone.lastPathComponent, milliseconds: 1_000, origin: .files), to: .newPiece, in: library)
        if let opened = library.piece?.id { addTeardownBlock { _ = await MusicCore.run { MusicCore.close(piece: opened) } } }
        let (made, summary) = try await newPieces(since: before)
        XCTAssertEqual(made.count, 1)
        XCTAssertTrue(summary.isRecordingOnly)
        XCTAssertNil(intake.landing, "a piece that is only its recording opens on it by itself")
    }

    /// Andrei's test of 1.20: a recording picked in «Добавить пьесу» made its piece and nothing showed. One recording
    /// opens on its screen, as one file with notes does.
    func testOneRecordingPickedInAddPieceOpensItsPiece() async throws {
        let before = Set(ProjectFiles.list(in: ProjectFiles.folder).map(\.url))
        let library = library()
        let tone = try intakeTone(named: "Picked \(UUID().uuidString.prefix(8)).wav")
        await PolkaLibraryAdding().add([tone], as: .recording, to: library)
        if let opened = library.piece?.id { addTeardownBlock { _ = await MusicCore.run { MusicCore.close(piece: opened) } } }
        let (made, _) = try await newPieces(since: before)
        XCTAssertEqual(library.piece?.file, made.first, "the piece of the recording is on the screen")
        XCTAssertNotNil(library.piece?.recording, "on its recording's screen")
    }

    func testAProtectedTrackPickedInAddPieceIsRefusedAsProtected() async throws {
        let library = library()
        let before = ProjectFiles.list(in: ProjectFiles.folder).count
        let bought = try intakeTone(named: "Autumn-live.m4p")
        let adding = PolkaLibraryAdding()
        await adding.add([bought], as: .recording, to: library)
        let bytes = Int64(try Data(contentsOf: bought).count)
        XCTAssertEqual(adding.notAdded?.files, [PolkaNotAdded.File(name: "Autumn-live.m4p", reason: .protected, bytes: bytes)], "canvas B-150")
        XCTAssertEqual(ProjectFiles.list(in: ProjectFiles.folder).count, before, "no piece is made of it")
        let (what, todo) = PolkaNotAddedDialog.words(.protected, UIText.of("ru"))
        XCTAssertEqual(what, "Запись защищена от копирования.")
        XCTAssertTrue(todo.hasPrefix("Подойдёт файл без защиты"))
    }

    /// #1438, step 4: a piece that is only a PDF takes one too; one that is only a recording does not.
    func testAPieceWithNotesOrAPdfTakesARecording() throws {
        func takes(_ fields: String) throws -> Bool {
            PolkaIntake.takesRecording(try XCTUnwrap(PieceSummary(answer: #"{"project":{\#(fields)}}"#)))
        }
        XCTAssertTrue(try takes(#""hasNotes":true"#))
        XCTAssertTrue(try takes(#""hasNotes":false,"document":true"#))
        XCTAssertTrue(try takes(#""hasNotes":false,"document":false,"originals":[{"id":"src_pdf","kind":"pdf"}]"#), "a PDF read where it lies")
        XCTAssertFalse(try takes(#""hasNotes":false,"originals":[{"id":"src_rec","kind":"audio"}]"#))
        XCTAssertFalse(try takes(#""hasNotes":true,"readOnly":true"#))
    }

    /// E-toprow-13: a piece whose PDF is not on this iPad does not open for the recording, and says so.
    func testAPieceWhosePdfIsElsewhereSaysSoAndLeavesNoScreen() async throws {
        let made = await LibraryLink.create(fileName: "Ballade.pdf", folder: "Chopin", sha256: CloudSync.hash(Data("pdf".utf8)), bytes: 3, pages: 1)
        let file = folder.appendingPathComponent("Ballade.motiff.json")
        try Data(try XCTUnwrap(made).utf8).write(to: file)
        let library = library()
        await library.reload()
        let entry = try XCTUnwrap(library.entries.first)
        XCTAssertEqual(PolkaIntake.pieces(of: library).map(\.url), [entry.url])
        let intake = PolkaIntake()
        let sound = PolkaIntake.Sound(url: try intakeTone(named: "Lesson.wav"), name: "Lesson.wav", milliseconds: 1_000, origin: .files)

        await intake.add(sound, to: .piece(entry.url), in: library)
        guard case .refused(let refused)? = intake.step else { return XCTFail("told") }
        XCTAssertEqual(refused.why, .notAdded(.pdfAway))
        XCTAssertNil(library.away, "no screen of it under the dialog")
        XCTAssertNil(intake.landing)
    }

    func testThePieceOnTheScreenIsSuggestedForARecording() async throws {
        let library = library()
        let piece = try await withNotes(library)
        let file = try XCTUnwrap(piece.file)
        await library.reload()
        XCTAssertEqual(PolkaIntake.pieces(of: library).map(\.url), [file])
        let place = PolkaIntakeWhere(library: library, chosen: nil)
        XCTAssertEqual(place.target, .piece(file), "the piece on the screen is suggested")
        XCTAssertEqual(PolkaIntakeWhere(library: library, chosen: .newPiece).target, .newPiece)
        let gone = PolkaIntake.Target.piece(URL(fileURLWithPath: "/library/gone.motiff.json"))
        XCTAssertEqual(PolkaIntakeWhere(library: library, chosen: gone).target, place.target, "a piece that left the library is no choice")
    }

    func testEveryRefusalSaysWhatHappenedAndWhatToDoInBothLanguages() {
        let whys: [PolkaIntake.Why] = [
            .sound(.protected), .sound(.unreadable), .sound(.noSpace), .sound(.noSound),
            .video(.protected), .video(.noSound), .video(.unreadable), .video(.noSpace),
            .notAdded(.notSaved), .notAdded(.soundUnread(nil)), .notAdded(.protected), .notAdded(.pdfAway), .unsaved,
        ]
        for language in ["ru", "en"] {
            let text = UIText.of(language)
            for why in whys {
                let words = PolkaIntakeWords.refusal(PolkaIntake.Refused(name: "Autumn-live.m4p", why: why), text)
                for said in [words.title, words.what, words.todo] {
                    XCTAssertFalse(said.isEmpty || said.hasPrefix("polka"), "\(why) in \(language): \(said)")
                    XCTAssertFalse(said.contains("{0}"), "\(why) in \(language): \(said)")
                }
            }
        }
        let russian = PolkaIntakeWords.refusal(PolkaIntake.Refused(name: "Autumn-live.m4p", why: .sound(.protected)), UIText.of("ru"))
        XCTAssertEqual(russian.title, "Эту запись открыть нельзя")
        XCTAssertTrue(russian.what.hasPrefix("«Autumn-live.m4p» защищена от копирования."), "canvas B-150")
        let added = PolkaIntakeWords.refusal(PolkaIntake.Refused(name: "Lesson.wav", why: .unsaved), UIText.of("ru"))
        XCTAssertEqual(added.title, "Запись добавлена", "a recording in the piece whose file was not written is not said to be not added")
        XCTAssertEqual(PolkaIntake.Why.unsaved.icon, .info)
        XCTAssertEqual(PolkaIntake.Why.video(.protected).icon, .lock)
        let sound = PolkaIntake.Sound(url: URL(fileURLWithPath: "/tmp/a.m4a"), name: "a.m4a", milliseconds: 127_000, origin: .files)
        XCTAssertEqual(PolkaIntakeWords.detail(of: sound, UIText.of("ru")), "2:07 · из «Файлов» · копия останется на этом iPad", "canvas B-149")
    }
}
