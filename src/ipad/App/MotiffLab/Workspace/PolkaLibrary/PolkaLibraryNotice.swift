import Foundation

/// A notice of the library, each its own (kit, «Весь холст в виде «Лист на пюпитре»»: two to four words, what explains
/// them folded into the notice's (i)): what it says, by what happened. The words alone; the screen shows and times it.
struct PolkaLibraryNotice: Equatable {
    /// What the library tells.
    enum What: Equatable {
        /// The tags of some pieces, or the playlists, were not written.
        case tags, playlists
        /// The piece of this title would not be deleted, or has neither notes nor a PDF nor a recording to open, or its PDF
        /// could not be read where it is kept, and why.
        case notDeleted(String), noNotes(String), pdfAway(String, AwayReason)
        /// Files gave nothing picked; a piece did not open, and why.
        case notPicked, notOpened(PolkaNotAdded.Reason)
        /// A label renamed or deleted in every piece, with the step that takes it back; that step taken back; a
        /// change of the labels that was not made, in music-core's or the disk's words.
        case labelRenamed(LabelFiles.Step), labelDeleted(LabelFiles.Step), labelsBack, labelsKept(String)
    }

    let text: String
    var detail: String?
    /// The step «Вернуть» takes back: a label renamed or deleted in every piece.
    var undo: LabelFiles.Step?
    let id = UUID()

    @MainActor
    init(_ what: What, _ text: UIText) {
        switch what {
        case .tags:
            self.text = text["polkaLibrary.told.tags"]
            detail = text["polkaLibrary.told.tags.more"]
        case .playlists:
            self.text = text["polkaLibrary.told.playlists"]
            detail = text["polkaLibrary.told.again"]
        case .notDeleted(let title):
            self.text = text["polkaLibrary.told.notDeleted"]
            detail = text.format("polkaLibrary.delete.failed", title)
        case .noNotes(let title):
            self.text = text["polkaLibrary.told.noNotes"]
            detail = text.format("polkaLibrary.noNotes", title)
        case .pdfAway(let title, .elsewhere), .pdfAway(let title, .missing), .pdfAway(let title, .folderLost(_)):
            self.text = text["polkaLibrary.told.pdfElsewhere"]
            detail = text.format("polkaLibrary.pdfElsewhere", title)
        case .pdfAway(let title, .offline), .pdfAway(let title, .changed), .pdfAway(let title, .unreadable):
            self.text = text["polkaLibrary.told.notOpened"]
            detail = text.format("polkaLibrary.pdfUnread", title)
        case .notPicked:
            self.text = text["polkaLibrary.told.notPicked"]
            detail = text["polkaLibrary.told.again"]
        case .notOpened(let reason):
            let (happened, todo) = PolkaNotAddedDialog.words(reason, text)
            self.text = text["polkaLibrary.told.notOpened"]
            detail = happened + " " + todo
        case .labelRenamed(let step):
            self.text = text["polkaLibrary.told.labelRenamed"]
            undo = step
        case .labelDeleted(let step):
            self.text = text["polkaLibrary.told.labelDeleted"]
            undo = step
        case .labelsBack:
            self.text = text["polkaLibrary.told.labelsBack"]
        case .labelsKept(let why):
            self.text = text["polkaLibrary.told.labelsKept"]
            detail = why
        }
    }
}
