import SwiftUI

/// What a piece with notes shows first in place of them, once: a recording just added to it from outside (PolkaIntake), or
/// the PDF its notes were just read from (PdfNotesReadings), or at once those notes, `shown`, at the page of the PDF; or the
/// screen of a piece just opened again (PolkaPieceReopening).
enum PolkaPieceLanding: Equatable {
    case recording(String)
    /// `followed`: what became of the work done in the notes that were removed before these.
    case notesOfPdf(shown: Bool, followed: String? = nil)
    /// The piece just opened again after a change of it, at a tick of its notes (nil: where it was left), and what is told of the change.
    case again(at: Double?, told: PolkaSessionNotice)

    /// What is on the screen from its first frame.
    var source: PolkaPieceMaterials.Source {
        if case .notesOfPdf = self { .pdf } else { .notes }
    }

    /// `piece` opening where this has it.
    func landing(_ piece: OpenPiece) -> OpenPiece {
        guard case .again(let tick?, _) = self else { return piece }
        var piece = piece
        piece.landing = .tick(tick)
        return piece
    }
}

/// Reads the piece's materials once its notes have landed with their marks (their call to music-core is not in a piece's
/// opening), again for a `landing` that comes later, and shows that; `landed` then says that it is shown.
struct PolkaPieceLands: ViewModifier {
    let session: PolkaPieceSession
    let materials: PolkaPieceMaterials
    let landing: PolkaPieceLanding?
    let landed: () -> Void
    /// The piece's materials have been read once.
    @State private var read = false

    func body(content: Content) -> some View {
        content.task(id: landing) {
            guard landing != nil || !read else { return }
            _ = await session.score.whenRendered()
            guard !Task.isCancelled else { return }
            materials.doubtful = { [weak score = session.score] in score?.checkModel.check.doubtful.count ?? 0 }
            await materials.read()
            read = true
            guard let landing, !Task.isCancelled else { return }
            switch landing {
            case .recording(let id):
                materials.show(recording: id)
            case .notesOfPdf(let shown, let followed):
                session.show(Self.ready(session.score.checkModel.check, followed: followed, offer: !shown, session.text))
                if shown { materials.showNotes() }
            case .again(_, let told):
                session.show(told)
            }
            landed()
        }
    }

    /// «Ноты готовы. 2 места под вопросом, страница 2 не прочитана.» (canvas PD-17), one or two unread pages named and more
    /// counted, what `followed` into them, with the way to the notes where they do not show at once (`offer`).
    static func ready(_ check: CheckShelf, followed: String? = nil, offer: Bool, _ text: UIText) -> PolkaSessionNotice {
        var facts: [String] = []
        if !check.doubtful.isEmpty { facts.append(text.count("polkaPdf.notes.doubtful", check.doubtful.count)) }
        if !check.unreadPages.isEmpty { facts.append(UnreadPage.words(check.unreadPages, text)) }
        let more = facts.joined(separator: ", ")
        let words = [text["polkaPdf.notes.ready"], more.isEmpty ? nil : more.prefix(1).uppercased() + more.dropFirst(), followed].compactMap { $0 }
        return PolkaSessionNotice(text: words.map { $0 + "." }.joined(separator: " "), offer: offer ? .openNotes : nil, waits: true)
    }
}
