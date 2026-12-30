import os
import PhotosUI
import SwiftUI

/// How a recording comes into the library from outside «Добавить пьесу»'s own file picker (2.0 stage 2; brief 4.1.13,
/// 4.13.2, 6.5, 7.20, 7.21; canvas B-149, B-150, B-152): a sound's file another app shares or «Файлы» opens with the
/// app, the sound taken from a video. The one owner of what is asked of the musician about it (`step`: where the
/// recording goes, the video's stretch, why it cannot be taken) and of the adding itself: to a piece of the library,
/// as one more original whose sound this iPad keeps, or as a new piece that is only the recording; the piece then
/// opens on the recording (`landing`). The library's root shows its dialogs over whichever screen is on
/// (PolkaIntakeDialogs) and hands it the library. Nothing leaves the iPad here.
@MainActor
final class PolkaIntake: ObservableObject {
    static let shared = PolkaIntake()

    /// Where a recording goes: a piece of the library, by its project file, or a new piece of its own.
    enum Target: Equatable {
        case piece(URL)
        case newPiece
    }

    /// How a sound came: a file opened where it lies («Файлы»), a copy iPadOS made of what another app shared, the
    /// sound taken from a video.
    enum Origin: Equatable {
        case files, shared, video
        #if INTERNAL_TOOLS
        /// A download of the test build.
        case byLink
        #endif
    }

    /// A sound the iPad can take, ready to be added.
    struct Sound: Equatable, Identifiable {
        let id = UUID()
        let url: URL
        /// Its name as the musician sees it: the file's, or the name given to a video's sound.
        let name: String
        /// How long it is; nil while the iPad still looks at the file.
        var milliseconds: Int?
        let origin: Origin
        /// The folder made for the sound under the temporary folder, removed once it is added or given up.
        var temporary: URL?
    }

    /// Why nothing was added: the file or video is refused (B-150), or the adding did not work (brief 6.5); or the
    /// recording was added to the piece but the piece's file could not be written now (`unsaved`).
    enum Why: Equatable {
        case sound(RecordingIntake.Refusal)
        case video(RecordingIntake.Refusal)
        case notAdded(PolkaNotAdded.Reason)
        // E-intake-10 (docs/ui-edge-cases.md).
        case unsaved
    }

    struct Refused: Equatable {
        /// The file's name, when there is one to name.
        let name: String?
        let why: Why
    }

    /// What is asked of the musician now.
    enum Step {
        case choosing(Sound)
        case video(VideoSoundSession)
        case refused(Refused)
        #if INTERNAL_TOOLS
        case byLink
        #endif
    }

    /// The recording a piece opens on: the piece's file and the recording among its originals.
    struct Landing: Equatable {
        let file: URL
        let original: String
    }

    /// What is asked now. A video's session that is left (another step, or none) is closed here, the one place: its
    /// sound stops and the copy the system made of the video goes (`VideoSoundSession.close`).
    @Published private(set) var step: Step? {
        didSet {
            guard case .video(let left) = oldValue else { return }
            if case .video(let shown) = step, shown === left { return }
            left.close()
        }
    }
    /// A file that came is being looked at, a recording added or a video's stretch written: the dialog waits, and a
    /// file that comes meanwhile is not taken.
    @Published private(set) var busy = false
    /// The file that came being looked at (`arrived`), which «Отмена» gives up; nil while none is.
    private var looking: Task<Void, Never>?
    /// The video's stretch being written (`takeSound`), which «Отмена» stops; nil while none is.
    private var writing: Task<Result<URL, RecordingIntake.Refusal>, Never>?
    @Published private(set) var landing: Landing?
    /// The system's picker of videos is open («Звук из видео» of «Добавить пьесу», `pickVideo`).
    @Published var pickingVideo = false

    // MARK: - What comes

    /// A file another app shared with the app or «Файлы» opened with it (`onOpenURL`): a video goes to «Звук из
    /// видео», a sound is asked at once where it goes while the iPad looks at its file, then added or refused in words
    /// (E-intake-11, docs/ui-edge-cases.md); one that its name says is no sound or protected is looked at first. A file
    /// that comes while another is looked at or a recording is being added is not taken (one thing at a time, `busy`
    /// from this call on), and a copy iPadOS made of it is removed at once.
    func arrived(_ url: URL) {
        guard url.isFileURL else { return }
        guard !busy else { return RecordingIntake.finished(with: url) }
        dismiss()
        let mark = PolkaSpeed.begin(PolkaSpeed.intakeChoice)
        if RecordingIntake.kind(of: url) == .video {
            // A copy iPadOS made of a video another app shared goes with its session.
            show(VideoSoundSession(video: url, origin: .file, temporary: RecordingIntake.isInboxCopy(url) ? url : nil))
            return Self.endWhenDrawn(mark)
        }
        busy = true
        let sound = Sound(url: url, name: url.lastPathComponent, origin: RecordingIntake.isInboxCopy(url) ? .shared : .files)
        let asksAtOnce = RecordingIntake.kind(of: url) == .sound && !RecordingIntake.isProtectedByName(url)
        if asksAtOnce {
            step = .choosing(sound)
            Self.endWhenDrawn(mark)
        }
        looking = Task {
            let checked = await RecordingIntake.check(url)
            guard !Task.isCancelled else { return }
            looking = nil
            busy = false
            switch checked {
            case .success(let milliseconds):
                var read = sound
                read.milliseconds = milliseconds
                step = .choosing(read)
            case .failure(let refusal):
                RecordingIntake.finished(with: url)
                step = .refused(Refused(name: url.lastPathComponent, why: .sound(refusal)))
            }
            if !asksAtOnce { Self.endWhenDrawn(mark) }
        }
    }

    /// «Звук из видео» opens on a video (one that came as a file, one picked in «Фото», the walk's seed).
    func show(_ video: VideoSoundSession) {
        step = .video(video)
    }

    private static func endWhenDrawn(_ mark: OSSignpostIntervalState) {
        DispatchQueue.main.async { PolkaSpeed.end(PolkaSpeed.intakeChoice, mark) }
    }

    /// «Звук из видео» of «Добавить пьесу»: the system's picker of videos opens (it asks for no access to «Фото»).
    func pickVideo() {
        guard !busy else { return }
        dismiss()
        pickingVideo = true
    }

    /// The video picked in the system's picker (nil: the picker closed with none): its copy is read for «Звук из
    /// видео»; a video that could not be handed over (not loaded from iCloud, no room for its copy) is refused in
    /// words, for want of free space when the system says that is why.
    func picked(_ item: PhotosPickerItem?) {
        guard let item, !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            do {
                guard let video = try await item.loadTransferable(type: PickedVideo.self) else {
                    step = .refused(Refused(name: nil, why: .video(.unreadable)))
                    return
                }
                show(VideoSoundSession(video: video.url, origin: .photos, temporary: video.folder))
            } catch {
                step = .refused(Refused(name: nil, why: .video(VideoSound.isOutOfSpace(error) ? .noSpace : .unreadable)))
            }
        }
    }

    /// «Звук из видео» found that the video's sound cannot be taken (protected, none in it, not read): said plainly
    /// in its place, as a protected track is (Andrei's answer 4); the session is left, so a copy of the video goes.
    func refuse(video: VideoSoundSession, _ refusal: RecordingIntake.Refusal) {
        guard case .video(let shown) = step, shown === video else { return }
        step = .refused(Refused(name: nil, why: .video(refusal)))
    }

    #if INTERNAL_TOOLS
    /// «Добавить по ссылке» (test build only): the dialog that asks for the link.
    func askLink() {
        guard !busy else { return }
        dismiss()
        step = .byLink
    }

    /// A download of the test build is being made, or is over.
    func downloading(_ on: Bool) {
        busy = on
    }
    #endif

    // MARK: - Adding

    /// The stretch marked in «Звук из видео» written as a sound, then added as any recording; a stretch that could
    /// not be written is refused in words. «Отмена» while it is written stops the writing and leaves the dialog
    /// (`dismiss`), with nothing written left behind.
    /// E-video-8 (docs/ui-edge-cases.md).
    func takeSound(of video: VideoSoundSession, named name: String, to target: Target, in library: LibraryModel) async {
        guard !busy else { return }
        let writing = Task { await video.take(named: name) }
        self.writing = writing
        busy = true
        let taken = await writing.value
        self.writing = nil
        busy = false
        if writing.isCancelled {
            if case .success(let url) = taken { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
            return dismiss()
        }
        switch taken {
        case .success(let url):
            let sound = Sound(url: url, name: url.lastPathComponent, milliseconds: video.chosen.count, origin: .video,
                              temporary: url.deletingLastPathComponent())
            await add(sound, to: target, in: library)
        case .failure(let refusal):
            step = .refused(Refused(name: nil, why: .video(refusal)))
        }
    }

    /// The sound added where the musician chose: as a new piece that is only the recording (`RecordingPiece.make`),
    /// which then opens; or to a piece of the library, which is opened first when it is not the one on the screen,
    /// so the recording is added to the one copy of it open in music-core (`RecordingIntake.add`), and then shows
    /// the recording (`landing`). Either way the sound's file is done with: a copy iPadOS made and a folder made for
    /// it are removed. What did not work is told with what to do; a recording added whose piece's file could not be
    /// written now is told as added (`unsaved`), so that it is not added twice.
    func add(_ sound: Sound, to target: Target, in library: LibraryModel) async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        var failed: PolkaNotAdded.Reason?
        var unsaved = false
        switch target {
        case .newPiece:
            switch await RecordingPiece.make(sound.url, language: library.language) {
            case .success(let file):
                await library.reload()
                failed = await open(file, in: library)
            case .failure(let failure):
                failed = PolkaNotAdded.reason(failure)
            }
        case .piece(let file):
            if library.piece?.file != file { failed = await open(file, in: library) }
            if failed == nil, let piece = library.piece {
                switch await RecordingIntake.add(sound.url, to: piece, now: SourcesController.now()) {
                case .success(let added):
                    landing = Landing(file: file, original: added.original)
                    unsaved = !added.saved
                case .failure(let failure):
                    failed = PolkaNotAdded.reason(failure)
                }
            }
        }
        finish(sound)
        let why: Why? = failed.map(Why.notAdded) ?? (unsaved ? Why.unsaved : nil)
        step = why.map { .refused(Refused(name: sound.name, why: $0)) }
    }

    /// A sound's file picked for the piece on the screen, in `file` («Добавить материал»): there is nothing to ask, so it is looked at and
    /// added there at once, or refused in words.
    func take(_ url: URL, to file: URL, in library: LibraryModel) async {
        guard !busy else { return }
        dismiss()
        busy = true
        let checked = await RecordingIntake.check(url)
        busy = false
        switch checked {
        case .success(let milliseconds):
            await add(Sound(url: url, name: url.lastPathComponent, milliseconds: milliseconds, origin: .files), to: .piece(file), in: library)
        case .failure(let refusal):
            step = .refused(Refused(name: url.lastPathComponent, why: .sound(refusal)))
        }
    }

    /// The piece opened on its screen as from the library; nil when it is the piece on the screen now, else why not.
    private func open(_ file: URL, in library: LibraryModel) async -> PolkaNotAdded.Reason? {
        PolkaSpeed.beginOpening()
        library.showProblem(nil)
        await library.openProject(file)
        if library.piece?.file == file { return nil }
        PolkaSpeed.endOpening()
        defer { library.showProblem(nil) }
        // Its PDF is not here to open it on: the library keeps no screen of it, which would come up under the dialog (E-toprow-13).
        if library.away?.url == file {
            library.away = nil
            return .pdfAway
        }
        return library.failure.map { PolkaNotAdded.reason($0, nil) } ?? .notSaved
    }

    /// The piece's screen has shown the recording it opened on, or the piece gave way to another.
    func landed() {
        landing = nil
    }

    // MARK: - Closing

    /// The dialog closed, by «Отмена», «Понятно» or a touch outside: what was asked is given up, and nothing of the
    /// file is left behind (a copy iPadOS made, a folder made for a sound; a video's copy goes with its session as the
    /// step is left). A file still looked at is given up with it. While a video's stretch is written the writing stops,
    /// and the dialog goes once it has; not while a recording is being added.
    func dismiss() {
        if let writing { return writing.cancel() }
        if let looking {
            looking.cancel()
            self.looking = nil
            busy = false
        }
        guard !busy else { return }
        if case .choosing(let sound) = step { finish(sound) }
        step = nil
    }

    /// The app goes to the background: what iPadOS left in the app's Inbox that no dialog is about (a file shared
    /// while the app was stopped before it was taken or given up) is removed; the file the dialog on the screen is
    /// about stays. Nothing while a file is looked at or added. Not at launch: a file shared with an app that was not
    /// running is put in the Inbox before the app starts, and handed to it only after.
    /// E-intake-9 (docs/ui-edge-cases.md).
    func clearInbox() {
        guard !busy else { return }
        switch step {
        case .choosing(let sound): RecordingIntake.clearInbox(keeping: [sound.url])
        case .video(let session): RecordingIntake.clearInbox(keeping: [session.video])
        default: RecordingIntake.clearInbox(keeping: [])
        }
    }

    /// Whether «Отмена» can act while the dialog says «Добавляется…»: only a video's stretch being written stops.
    var stoppable: Bool {
        writing != nil
    }

    private func finish(_ sound: Sound) {
        RecordingIntake.finished(with: sound.url)
        if let temporary = sound.temporary { try? FileManager.default.removeItem(at: temporary) }
    }

    // MARK: - Where a recording may go

    /// The pieces a recording can be added to, as the library orders them: those with notes or a PDF that are not opened to
    /// read (canvas B-149, B-75). A piece that is only a recording shows its one recording.
    static func pieces(of library: LibraryModel) -> [LibraryEntry] {
        library.entries.filter { library.summaries[$0.url].map(takesRecording) ?? false }
    }

    static func takesRecording(_ piece: PieceSummary) -> Bool {
        !piece.readOnly && (piece.hasNotes || piece.document || piece.originals.contains(where: \.isDocument))
    }

    /// Where a recording goes before the musician chooses: the piece on the screen when it can take one, else the one
    /// opened last that can, else a new piece.
    static func suggested(among pieces: [LibraryEntry], open: URL?, recent: [URL]) -> Target {
        let files = Set(pieces.map(\.url))
        if let open, files.contains(open) { return .piece(open) }
        return recent.first(where: files.contains).map(Target.piece) ?? .newPiece
    }
}
