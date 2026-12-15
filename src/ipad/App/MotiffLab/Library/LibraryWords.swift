import Foundation

// The old interface's words for what the library's kept types tell by a code, and its old API by words (v2.0 stage 0,
// docs/v20-kept-layer.md): it goes with `UIText` at the cutover, and no kept type reads it.

extension LibraryModel {
    /// The library in `text`'s language (the old interface's and the tests' way in).
    convenience init(
        text: UIText = .current,
        folder: @escaping () -> URL = { ProjectFiles.folder },
        defaults: UserDefaults = .standard,
        remove: @escaping (URL) throws -> Void = { try FileManager.default.removeItem(at: $0) },
        opened: @escaping @MainActor (URL?) -> Void = { _ in },
        pieceLeft: @escaping @MainActor () -> Void = {}
    ) {
        self.init(language: text.language, folder: folder, defaults: defaults, remove: remove, opened: opened, pieceLeft: pieceLeft)
    }

    /// The words of the library's language.
    var text: UIText { UIText.of(language) }

    /// The line under the library's header: why a step did not work, or nil.
    var problem: String? { failure.map { $0.words(text) } }

    /// The one quiet line about the playlists (E-playlists-6), or nil.
    var playlistsNote: String? { playlistsNotice.map { $0.words(text) } }

    /// A piece the app carries opened with the tag «Классика» in the library's language.
    func openStarter(_ starter: StarterPiece) async {
        await openStarter(starter, tag: text["starter.tag"])
    }
}

extension LibraryProblem {
    func words(_ text: UIText) -> String {
        switch self {
        case .deleteFailed(let title): text.format("library.deleteFailed", title)
        case .playlistsFailed: text["library.playlistsFailed"]
        case .clearedElsewhere: text["testLibrary.clearedElsewhere"]
        case .notDownloaded(let failure): text[failure.key]
        case .project(let error): error.message
        case .opening(let error): error.message
        case .said(let words): words
        }
    }
}

extension PlaylistsNotice {
    func words(_ text: UIText) -> String {
        switch self {
        case .damaged: text["library.playlistsDamaged"]
        case .laterBuild: text["library.playlistsReadOnly"]
        case .newerOnline: text["library.playlistsNewerOnline"]
        }
    }
}

extension LibraryShelf {
    /// When a piece was opened, in words relative to now in the interface's language: «вчера», «3 дня назад», "yesterday";
    /// a time ahead of this iPad's clock (another device's) is said as now (E-lib-4). The line, the panel's row and the
    /// card of «Продолжить» say it so.
    static func when(_ date: Date, _ text: UIText, now: Date = Date()) -> String {
        // The format style counts from the clock, not from `now`: the formatter counts from `now`.
        let formatter = RelativeDateTimeFormatter()
        formatter.dateTimeStyle = .named
        formatter.locale = Locale(identifier: text.language)
        return formatter.localizedString(for: min(date, now), relativeTo: now)
    }
}

extension LibrarySource {
    /// Its icon in the kit.
    var icon: String {
        switch self {
        case .pdf: "pages"
        case .notes: "notes"
        // As Sources marks notes recognised from a PDF or a recording (`SourceLayers`).
        case .scanned: "fromPdf"
        case .heard: "fromRec"
        case .recording: "mic"
        case .photos: "camera"
        case .midi: "roll"
        // The Pen's mode, where marks are made, and the selection's «Черновик».
        case .marks: "pen"
        case .drafts: "assemble"
        case .guitar: "guitar"
        }
    }

    /// Its name, for the tooltip and VoiceOver.
    func label(_ text: UIText) -> String {
        switch self {
        case .pdf: text["library.source.pdf"]
        case .notes: text["library.source.notes"]
        case .scanned: text["library.source.scanned"]
        case .heard: text["library.source.heard"]
        case .recording: text["library.source.recording"]
        case .photos: text["library.source.photos"]
        case .midi: text["library.source.midi"]
        case .marks: text["library.source.marks"]
        case .drafts: text["library.source.drafts"]
        case .guitar: text["library.source.guitar"]
        }
    }
}

extension AwayReason {
    /// One line on why the file could not be read.
    func text(_ text: UIText) -> String {
        switch self {
        case .missing: text["folderImport.missingTitle"] + ". " + text["folderImport.missingLine"]
        case .offline: text["folderImport.offlineTitle"]
        case .folderLost(let place): text.format("folderImport.folderLostLine", place)
        case .changed: text["originals.changed"]
        case .elsewhere: text["folderImport.awayTitle"]
        case .unreadable: text["originals.unreadable"]
        }
    }
}

extension UIText {
    /// Why a PDF could not be read where it lies (`AwayReason.text`), for a caller that holds it as an error (the library's
    /// recognition, `RecognitionWords`); nil for another error.
    func awayReason(_ error: Error) -> String? {
        (error as? AwayReason)?.text(self)
    }
}
