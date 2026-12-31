import Foundation

/// The notes of the draft's rows on their sheet: what music-core compared and wrote last, engraved (DraftEngraver) for the sheet's width and the size
/// of the words, and shown on the page (PolkaDraftSheet), again as one of these changes.
@MainActor
final class PolkaDraftNotes {
    /// A place's rows, from music-core.
    struct Read {
        let lanes: DraftLanesAnswer
        let notes: DraftNotationAnswer
        let rows: [PolkaDraftRow]
    }

    let sheet: PolkaDraftSheet
    private let text: UIText
    private var read: Read?
    /// How much larger than usual the musician reads the words, and how wide the sheet is.
    private var looks: (text: Double, width: CGFloat)?

    init(sheet: PolkaDraftSheet, text: UIText) {
        self.sheet = sheet
        self.text = text
    }

    /// Shows what was `read`; false when its notes could not be laid out.
    func show(_ read: Read) async -> Bool {
        self.read = read
        return await engrave()
    }

    /// The sheet's `width`, the last one with none given, and how large the words are: ordinary notes fill the width anew, engraved again. False when they could not be.
    func looks(text: Double, width: CGFloat?) async -> Bool {
        guard let width = width ?? looks?.width, looks?.text != text || looks?.width != width else { return true }
        looks = (text, width)
        return await engrave()
    }

    private func engrave() async -> Bool {
        guard let read, let looks else { return true }
        let drawn = await DraftEngraver.engrave(read.notes.documents, plain: read.lanes.plain, width: looks.width)
        // Other notes came, or the sheet changed, meanwhile: another call shows it.
        guard let now = self.looks, looks == now, self.read?.notes == read.notes else { return true }
        guard let drawn else { return false }
        let rows = read.notes.rows.compactMap { notes in read.rows.first { $0.variant == notes.variant }?.shown(notes, text) }
        sheet.show(DraftSheetShown(notes: drawn, rows: rows, open: read.lanes.written.inPiece == nil ? "" : text["polkaDraft.open"], text: looks.text))
        return true
    }
}
