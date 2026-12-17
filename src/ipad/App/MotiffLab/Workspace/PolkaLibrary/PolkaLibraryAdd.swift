import PDFKit
import SwiftUI
import UniformTypeIdentifiers

/// A way into the library (brief 4.1.9, 4.1.13; canvas B-26): a file with notes, a PDF, photos of the pages (pictures
/// picked in Files; the camera's screen is a later stage's), a recording's file, and since stage 2 the sound of a
/// video picked in «Фото» (brief 4.1.13, canvas B-152; the canvas has no row for it yet, track note
/// claude-v20-s2-intake). A folder is left out: what it adds is shown first on «Что нашлось в папке» (B-114), a later
/// stage's screen (track note claude-v20-s1-library).
enum PolkaLibraryWay: String, CaseIterable, Identifiable {
    case notes, pdf, photos, recording, video

    var id: String { rawValue }

    var icon: PolkaIconName {
        switch self {
        case .notes: .note
        case .pdf: .pdf
        case .photos: .camera
        case .recording: .wave
        case .video: .play
        }
    }

    /// What Files offers for it: the kept ways in (`OpenPiece.openable`, `PhotoPiece.images`), a sound's file for a
    /// recording. A video is never added as a file (brief 4.1.13: only the sound of the stretch the musician marks
    /// is kept), so it is not among a recording's files, and its own way opens the system's picker of «Фото», not Files.
    var types: [UTType] {
        switch self {
        case .notes: OpenPiece.openable.filter { $0 != .pdf }
        case .pdf: [.pdf]
        case .photos: PhotoPiece.images
        case .recording: [.audio]
        case .video: []
        }
    }

    /// Whether the way leads to Pro later (canvas B-26: «распознать скан», «распознать ноты», «ноты из записи»).
    var pro: Bool { self != .notes }

    /// The ways «Добавить пьесу» offers now. A PDF and photos of pages are left out until the piece screen shows them
    /// and recognises them (plan of 2.0, stage 7): added today, they made a piece with nothing to open (Andrei's choice
    /// of 2026-12-17 after the test of 1.20).
    static let offered: [PolkaLibraryWay] = [.notes, .recording, .video]
}

/// Files picked to add, made into pieces one by one through the kept paths (brief 4.1.9: one way to add, whatever asks):
/// a file with notes or a PDF as the library opens it (`LibraryModel.open`, saved as a new piece), a recording as a piece
/// of its own (`RecordingPiece.make`), the pictures picked together as one piece of their pages (`PhotoPiece.make`). One file with notes or one recording opens on its screen; several stay in the library, and while
/// they are added no piece screen shows (`several`). What did not become a piece is told at the end, each file with what
/// happened and what to do (brief 6.5; canvas B-139). The root owns it, so the piece screen waits for it.
@MainActor
final class PolkaLibraryAdding: ObservableObject {
    /// Why a file made no piece.
    enum Reason: Error, Equatable {
        case locked, unreadablePdf, unread(String?), notSaved, soundUnread(String?), picture
        /// A recording protected from copying (canvas B-150).
        case protected
    }

    struct File: Identifiable, Equatable {
        let name: String
        let reason: Reason
        var id: String { name }
    }

    /// The files picked and those that made no piece.
    struct NotAdded: Equatable {
        let picked: Int
        let files: [File]
    }

    @Published private(set) var busy = false
    @Published private(set) var several = false
    @Published var notAdded: NotAdded?

    func add(_ urls: [URL], as way: PolkaLibraryWay, to library: LibraryModel) async {
        guard !busy, !urls.isEmpty else { return }
        busy = true
        several = urls.count > 1
        var failed: [File] = []
        var made: URL?
        if way == .photos {
            if let reason = await addPhotos(urls, library) { failed = urls.map { File(name: $0.lastPathComponent, reason: reason) } }
        } else {
            for url in urls {
                switch await addOne(url, way, library) {
                case .success(let file): made = file
                case .failure(let reason): failed.append(File(name: url.lastPathComponent, reason: reason))
                }
            }
        }
        if way == .recording || way == .photos { await library.reload() }
        // One recording opens on its screen as one file with notes does (Andrei's test of 1.20: «ничего не происходит»).
        if !several, way == .recording, let made { await library.openProject(made) }
        // Several stay in the library; one that is a PDF alone has no piece screen yet.
        if several || !(library.piece.map(PolkaLibraryRoot.opens) ?? true) { library.piece = nil }
        library.showProblem(nil)
        several = false
        busy = false
        if !failed.isEmpty { notAdded = NotAdded(picked: urls.count, files: failed) }
    }

    /// The pictures as the pages of one piece; none is made when one of them cannot be read.
    private func addPhotos(_ urls: [URL], _ library: LibraryModel) async -> Reason? {
        switch await PhotoPiece.make(images: urls, language: library.language) {
        case .success: return nil
        case .failure(.unreadable): return .picture
        case .failure(.notMade): return .notSaved
        }
    }

    /// One file made into a piece: the new piece's file for a recording (nil for a file the library opened itself), or why
    /// it made none.
    private func addOne(_ url: URL, _ way: PolkaLibraryWay, _ library: LibraryModel) async -> Result<URL?, Reason> {
        if way == .recording {
            if await RecordingIntake.isProtected(url) { return .failure(.protected) }
            return await RecordingPiece.make(url, language: library.language).map { Optional($0) }.mapError(Self.reason)
        }
        library.showProblem(nil)
        await library.open(.success(url))
        return library.failure.map { .failure(Self.reason($0, url)) } ?? .success(nil)
    }

    /// Why a recording made no piece or did not get into one, as the musician is told it.
    static func reason(_ failure: RecordingPiece.Failure) -> Reason {
        switch failure {
        case .unopened(let words): .soundUnread(words)
        case .soundNotKept: .soundUnread(nil)
        case .notSaved: .notSaved
        }
    }

    /// The library's problem with a file (a PDF picked, when `url` is given), as the musician is told it.
    static func reason(_ problem: LibraryProblem, _ url: URL?) -> Reason {
        switch problem {
        case .opening(let error):
            if error.reason == .unreadablePdf { return url.map(locked) ?? false ? .locked : .unreadablePdf }
            if case .said(let words) = error.reason { return .unread(words) }
            return .unread(nil)
        case .project:
            return .notSaved
        case .said(let words):
            return .unread(words)
        default:
            return .unread(nil)
        }
    }

    /// A PDF that asks for a password (canvas B-139, «Защищён паролем»).
    private static func locked(_ url: URL) -> Bool {
        let lent = url.startAccessingSecurityScopedResource()
        defer { if lent { url.stopAccessingSecurityScopedResource() } }
        return PDFDocument(url: url)?.isLocked ?? false
    }
}

/// «Добавить пьесу» (canvas B-26): the ways in, each its icon on a `surface-3` tile, its name and one line, what it
/// leads to in Pro beside it, then what stays on the iPad.
struct PolkaLibraryAddDialog: View {
    let text: UIText
    let close: () -> Void
    let choose: (PolkaLibraryWay) -> Void

    var body: some View {
        PolkaLibraryDialog(title: text["polkaLibrary.add"], width: PolkaMeasure.dialogWidth, close: close) {
            PolkaLibraryCloseButton(title: text["polkaLibrary.close"], close: close)
        } content: {
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                ForEach(PolkaLibraryWay.offered) { way in
                    PolkaLibraryWayRow(icon: way.icon, title: text["polkaLibrary.way." + way.rawValue],
                                       line: text["polkaLibrary.way." + way.rawValue + ".line"],
                                       pro: way.pro ? text["polkaLibrary.way." + way.rawValue + ".pro"] : nil) { choose(way) }
                }
                #if INTERNAL_TOOLS
                // «Добавить по ссылке» (canvas B-151): only the test build has the row, its words and what it opens.
                PolkaLinkRow {
                    close()
                    PolkaIntake.shared.askLink()
                }
                #endif
            }
        } footer: {
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                Text(text["polkaLibrary.add.private"])
                Text(text["polkaLibrary.add.toPiece"])
            }
            .polkaText(PolkaType.caption)
            .foregroundStyle(PolkaColor.textMuted)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(PolkaSpace.xl)
            .overlay(alignment: .top) { PolkaRule() }
        }
    }
}

/// A way's row in «Добавить пьесу» (canvas B-26): its icon on a `surface-3` tile, its name and one line, and what it
/// leads to in Pro beside it.
struct PolkaLibraryWayRow: View {
    let icon: PolkaIconName
    let title: String
    let line: String
    /// What the way leads to in Pro later; nil for a way that leads to nothing of Pro.
    var pro: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: PolkaSpace.md) {
                PolkaIcon(icon, size: PolkaMeasure.iconLarge)
                    .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                    .background(PolkaColor.surface3, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
                PolkaTitleAndDetail(title: title, detail: line)
                Spacer(minLength: PolkaSpace.sm)
                if let pro {
                    Text(pro).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                    PolkaLibraryProMark()
                }
                PolkaIcon(.right, size: PolkaMeasure.iconSmall)
            }
            .foregroundStyle(PolkaColor.ink)
            .padding(PolkaSpace.sm)
            .frame(minHeight: PolkaSize.control)
            .contentShape(Rectangle())
        }
        .buttonStyle(PolkaPressStyle(surface: .paper, cornerRadius: PolkaRadius.lg))
    }
}

/// «Pro» beside what a way leads to (canvas B-26): `brass-text` in a frame of its colour, corners `radius.xs`.
struct PolkaLibraryProMark: View {
    var body: some View {
        Text(verbatim: "Pro")
            .polkaText(PolkaType.appLabel)
            .foregroundStyle(PolkaColor.brassText)
            .padding(.horizontal, PolkaSpace.xs)
            .padding(.vertical, PolkaSpace.xxs)
            .overlay {
                RoundedRectangle(cornerRadius: PolkaRadius.xs)
                    .strokeBorder(PolkaColor.brassText, lineWidth: PolkaMeasure.controlBorderWidth)
            }
    }
}

/// «Добавлены не все файлы» (brief 6.5; canvas B-139): how many of the files picked were added, then each one that made
/// no piece, what happened in bold and what to do after it, and «Понятно».
struct PolkaLibraryNotAddedDialog: View {
    let report: PolkaLibraryAdding.NotAdded
    let text: UIText
    let close: () -> Void

    var body: some View {
        PolkaLibraryDialog(title: text[report.picked == 1 ? "polkaLibrary.notAdded.one" : "polkaLibrary.notAdded.title"],
                           width: PolkaMeasure.dialogWidth, close: close) {
            PolkaLibraryCloseButton(title: text["polkaLibrary.close"], close: close)
        } content: {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                Text(line).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                PolkaCard {
                    VStack(alignment: .leading, spacing: PolkaSpace.md) {
                        ForEach(report.files) { file in fileRow(file) }
                    }
                }
            }
        } footer: {
            PolkaLibraryDialogButtons {
                Button(text["polkaLibrary.notAdded.ok"], action: close).buttonStyle(.polka(.main))
            }
        }
        .onAppear { UIAccessibility.post(notification: .announcement, argument: line) }
    }

    private var line: String {
        guard report.picked > 1 else { return text["polkaLibrary.notAdded.oneLine"] }
        return text.format("polkaLibrary.notAdded.line", text.count("polkaLibrary.files", report.picked),
                           String(report.picked - report.files.count))
    }

    private func fileRow(_ file: PolkaLibraryAdding.File) -> some View {
        let (what, todo) = Self.words(file.reason, text)
        return HStack(alignment: .top, spacing: PolkaSpace.md) {
            PolkaIcon(.nodata, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.ink)
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                Text(file.name).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
                (Text(what).bold() + Text(verbatim: " " + todo))
                    .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.ink)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// What happened and what to do (brief 6.5: an error says what happened and what to do).
    static func words(_ reason: PolkaLibraryAdding.Reason, _ text: UIText) -> (String, String) {
        switch reason {
        case .locked: (text["polkaLibrary.reason.locked"], text["polkaLibrary.reason.locked.todo"])
        case .unreadablePdf: (text["polkaLibrary.reason.pdf"], text["polkaLibrary.reason.pdf.todo"])
        case .unread(let words): (text["polkaLibrary.reason.unread"], words ?? text["polkaLibrary.reason.unread.todo"])
        case .notSaved: (text["polkaLibrary.reason.notSaved"], text["polkaLibrary.reason.notSaved.todo"])
        case .soundUnread(let words): (text["polkaLibrary.reason.sound"], words ?? text["polkaLibrary.reason.sound.todo"])
        case .picture: (text["polkaLibrary.reason.picture"], text["polkaLibrary.reason.picture.todo"])
        case .protected: (text["polkaIntake.protected.short"], text["polkaIntake.protected.todo"])
        }
    }
}
