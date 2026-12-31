import Foundation

/// A message of the library, each its own (kit, «Сообщение»): what happened and what to do, in one line. The words alone; the screen shows and times it.
struct PolkaLibraryNotice: Equatable {
    /// What the library tells.
    enum What: Equatable {
        /// The tags of some pieces, or the playlists, were not written.
        case tags, playlists
        /// A piece would not be deleted, or the one of this title has neither notes nor a PDF nor a recording to open, or its PDF
        /// could not be read where it is kept, and why.
        case notDeleted, noNotes(String), pdfUnread(String)
        /// Files gave nothing picked; a piece did not open, and why.
        case notPicked, notOpened(PolkaNotAdded.Reason)
        /// A label renamed or deleted in every piece, with the step that takes it back; that step taken back; a
        /// change of the labels that was not made, in music-core's or the disk's words.
        case labelRenamed(LabelFiles.Step), labelDeleted(LabelFiles.Step), labelsBack, labelsKept(String)
        case ofStack(PolkaLibraryStackNews)
        /// The player has just signed in (AC-07).
        case signedIn(PolkaAccountWindows.Welcome)
        /// A take of the piece left, or under the library, failed: the words the piece has for it.
        case take(String)
    }

    /// What its button takes back: a label renamed or deleted in every piece («Вернуть»), a change of the stack («Отменить»).
    enum Back: Equatable {
        case labels(LabelFiles.Step), stack(StackStep)

        var title: String {
            switch self {
            case .labels: "polkaPiece.bringBack"
            case .stack: "polkaStack.undo"
            }
        }
    }

    let text: String
    var detail: String?
    var undo: Back?
    let id = UUID()

    /// The line as every screen shows it.
    var told: PolkaSessionNotice { PolkaSessionNotice(text: text, detail: detail) }

    @MainActor
    init(_ what: What, _ text: UIText) {
        switch what {
        case .tags:
            self.text = text["polkaLibrary.told.tags"]
            detail = text["polkaLibrary.told.again"]
        case .playlists:
            self.text = text["polkaLibrary.told.playlists"]
            detail = text["polkaLibrary.told.again"]
        case .notDeleted:
            self.text = text["polkaLibrary.told.notDeleted"]
            detail = text["polkaLibrary.told.again"]
        case .noNotes(let title):
            self.text = text.format("polkaLibrary.noNotes", title)
        case .pdfUnread(let title):
            self.text = text["polkaLibrary.told.notOpened"]
            detail = text.format("polkaLibrary.pdfUnread", title)
        case .notPicked:
            self.text = text["polkaLibrary.told.notPicked"]
            detail = text["polkaLibrary.told.again"]
        case .notOpened(let reason):
            let (happened, todo) = PolkaNotAddedDialog.words(reason, text)
            self.text = text["polkaLibrary.told.notOpened"]
            detail = happened + " " + todo
        case .signedIn(let welcome):
            self.text = welcome.words(text)
        case .take(let words):
            self.text = words
        case .labelRenamed(let step):
            self.text = text["polkaLibrary.told.labelRenamed"]
            undo = .labels(step)
        case .labelDeleted(let step):
            self.text = text["polkaLibrary.told.labelDeleted"]
            undo = .labels(step)
        case .labelsBack:
            self.text = text["polkaLibrary.told.labelsBack"]
        case .labelsKept(let why):
            self.text = text["polkaLibrary.told.labelsKept"]
            detail = why
        case .ofStack(let news):
            let (happened, more) = news.words(text)
            self.text = happened
            detail = more
            undo = news.step.map(Back.stack)
        }
    }
}

extension PolkaLibraryNotice.What {
    /// What is told of an opening that is over and brought no piece: a failure, or a PDF that cannot be read now; the library is rid
    /// of it. Nil for a piece that opened and for one whose PDF is not on this iPad, which has its screen (PD-03).
    @MainActor
    static func unopened(_ title: String, in library: LibraryModel) -> Self? {
        if let problem = library.failure {
            library.showProblem(nil)
            return .notOpened(PolkaNotAdded.reason(problem, nil))
        }
        guard let away = library.away, !away.reason.isAway else { return nil }
        library.away = nil
        return .pdfUnread(title)
    }
}
