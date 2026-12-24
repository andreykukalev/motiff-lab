import SwiftUI

/// What a piece with notes shows first in place of them, once: a recording just added to it from outside (PolkaIntake), or
/// the PDF its notes were just read from (PdfNotesReadings), or at once those notes, `shown`, at the page of the PDF.
enum PolkaPieceLanding: Equatable {
    case recording(String)
    case notesOfPdf(shown: Bool)

    /// What is on the screen from its first frame.
    var source: PolkaPieceMaterials.Source {
        if case .notesOfPdf = self { .pdf } else { .notes }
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
            await materials.read()
            read = true
            guard let landing, !Task.isCancelled else { return }
            switch landing {
            case .recording(let id):
                materials.show(recording: id)
            case .notesOfPdf(let shown):
                session.show(Self.ready(session.score.checkModel.check, offer: !shown, session.text))
                if shown { materials.showNotes() }
            }
            landed()
        }
    }

    /// «Ноты готовы. 2 места под вопросом, страница 2 не прочитана.» (canvas PD-17), one or two unread pages named and more
    /// counted, with the way to the notes where they do not show at once (`offer`).
    static func ready(_ check: CheckShelf, offer: Bool, _ text: UIText) -> PolkaSessionNotice {
        var facts: [String] = []
        if !check.doubtful.isEmpty { facts.append(text.count("polkaPdf.notes.doubtful", check.doubtful.count)) }
        switch check.unreadPages.count {
        case 0: break
        case 1: facts.append(text.format("polkaPdf.notes.page", String(check.unreadPages[0])))
        case 2: facts.append(text.format("polkaPdf.notes.pages", text.listed(check.unreadPages.map(String.init))))
        default: facts.append(text.count("polkaPdf.notes.unread", check.unreadPages.count))
        }
        let more = facts.joined(separator: ", ")
        let words = [text["polkaPdf.notes.ready"], more.isEmpty ? nil : more.prefix(1).uppercased() + more.dropFirst()].compactMap { $0 }
        return PolkaSessionNotice(text: words.map { $0 + "." }.joined(separator: " "), offer: offer ? .openNotes : nil, waits: true)
    }
}
