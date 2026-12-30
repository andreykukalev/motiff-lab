import PDFKit
import SwiftUI

/// The files picked to add that made no piece, and why each did not (brief 6.5; canvas B-139): what the library's
/// «Добавить пьесу» (`PolkaLibraryAdding`) and a file that comes from another app (`PolkaIntake`) both tell.
struct PolkaNotAdded: Equatable {
    /// Why a file made no piece.
    enum Reason: Error, Equatable {
        case locked, unreadablePdf, unread(String?), notSaved, soundUnread(String?), picture
        /// A recording protected from copying (canvas B-150).
        case protected
        /// The piece it was to go into has its PDF elsewhere, so it does not open.
        case pdfAway
    }

    struct File: Identifiable, Equatable {
        let name: String
        let reason: Reason
        var bytes: Int64?
        var id: String { name }
    }

    /// How many files were picked.
    let picked: Int
    let files: [File]
    /// The one PDF picked, when it asks for a password or is damaged: told on its own (canvas PD-01, PD-02).
    var pdf: File? { picked == 1 ? files.first { $0.reason == .locked || $0.reason == .unreadablePdf } : nil }

    /// Why a recording made no piece or did not get into one, as the musician is told it.
    @MainActor
    static func reason(_ failure: RecordingPiece.Failure) -> Reason {
        switch failure {
        case .unopened(let words): .soundUnread(words)
        case .soundNotKept: .soundUnread(nil)
        case .notSaved: .notSaved
        }
    }

    /// The library's problem with a file (a PDF picked, when `url` is given), as the musician is told it.
    @MainActor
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

/// «Добавлены не все файлы» (brief 6.5; canvas B-139): how many of the files picked were added, then each one that made
/// no piece, what happened in bold and what to do after it, and «Понятно».
struct PolkaNotAddedDialog: View {
    let report: PolkaNotAdded
    let text: UIText
    let close: () -> Void

    var body: some View {
        PolkaDialog(title: text[report.picked == 1 ? "polkaLibrary.notAdded.one" : "polkaLibrary.notAdded.title"],
                    width: PolkaMeasure.dialogWidth, close: close) {
            PolkaCloseButton(title: text["polkaLibrary.close"], close: close)
        } content: {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                Text(line).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                    ForEach(report.files) { file in
                        if file.id != report.files.first?.id { PolkaRule().padding(.horizontal, -PolkaFormMeasure.inset) }
                        fileRow(file)
                    }
                }
                .polkaPlate()
            }
        } footer: {
            PolkaDialogButtons {
                Button(text["polkaLibrary.notAdded.ok"], action: close).buttonStyle(.polka(.main))
            }
        }
        .polkaSaysOnOpening(line)
    }

    private var line: String {
        guard report.picked > 1 else { return text["polkaLibrary.notAdded.oneLine"] }
        return text.format("polkaLibrary.notAdded.line", text.count("polkaLibrary.files", report.picked),
                           String(report.picked - report.files.count))
    }

    private func fileRow(_ file: PolkaNotAdded.File) -> some View {
        let (what, todo) = Self.words(file.reason, text)
        return HStack(spacing: PolkaSpace.md) {
            PolkaIcon(.nodata, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.ink)
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                Text(file.name).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
                (Text(what).bold() + Text(verbatim: " " + todo))
                    .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.text2)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// What happened and what to do (brief 6.5: an error says what happened and what to do).
    static func words(_ reason: PolkaNotAdded.Reason, _ text: UIText) -> (String, String) {
        switch reason {
        case .locked: (text["polkaLibrary.reason.locked"], text["polkaLibrary.reason.locked.todo"])
        case .unreadablePdf: (text["polkaLibrary.reason.pdf"], text["polkaLibrary.reason.pdf.todo"])
        case .unread(let words): (text["polkaLibrary.reason.unread"], words ?? text["polkaLibrary.reason.unread.todo"])
        case .notSaved: (text["polkaLibrary.reason.notSaved"], text["polkaLibrary.reason.notSaved.todo"])
        case .soundUnread(let words): (text["polkaLibrary.reason.sound"], words ?? text["polkaLibrary.reason.sound.todo"])
        case .picture: (text["polkaLibrary.reason.picture"], text["polkaLibrary.reason.picture.todo"])
        case .pdfAway: (text["polkaIntake.pdfAway"], text["polkaIntake.pdfAway.todo"])
        case .protected: (text["polkaIntake.protected.short"], text["polkaIntake.protected.todo"])
        }
    }
}
