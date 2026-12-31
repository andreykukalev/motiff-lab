import Foundation

/// The notes of the draft's rows on their sheet: what music-core compared and wrote last, engraved (DraftEngraver) for the sheet's width and the size
/// of the words, and shown on the page (PolkaDraftSheet) with the piece's recording (PolkaDraftBeside), again as one of these changes.
@MainActor
final class PolkaDraftNotes {
    /// A place's rows, from music-core.
    struct Read {
        let lanes: DraftLanesAnswer
        let notes: DraftNotationAnswer
        let rows: [PolkaDraftRow]
        /// The row chosen once they show, or as its notes began to be changed by hand.
        var chosen: String?
    }

    let sheet: PolkaDraftSheet
    let beside: PolkaDraftBeside
    private let text: UIText
    private var read: Read?
    /// Changes the notes of the row chosen by hand: that row stands alone then.
    private weak var byHand: PolkaTryNotes?
    /// What was engraved last, of what was read and for the looks then.
    private var drawn: (notes: [String], of: Read, text: Double)?
    /// How much larger than usual the musician reads the words, and how wide the sheet is.
    private var looks: (text: Double, width: CGFloat)?

    init(sheet: PolkaDraftSheet, text: UIText, beside: PolkaDraftBeside) {
        self.sheet = sheet
        self.text = text
        self.beside = beside
        beside.changed = { [weak self] in self?.tell() }
    }

    /// Shows what was `read`; false when its notes could not be laid out.
    func show(_ read: Read) async -> Bool {
        self.read = read
        beside.take(read.lanes.recording)
        await byHand?.read(read)
        return await engrave()
    }

    /// The notes of the row `chosen` are changed by hand (canvas B-31), or the rows stand again (nil). False when they could not be laid out.
    func edits(_ byHand: PolkaTryNotes?, of chosen: String?) async -> Bool {
        self.byHand = byHand
        read?.chosen = chosen
        if let read { await byHand?.read(read) }
        return await engrave()
    }

    /// The sheet's `width`, the last one with none given, and how large the words are: ordinary notes fill the width anew, engraved again. False when they could not be.
    func looks(text: Double, width: CGFloat?) async -> Bool {
        guard let width = width ?? looks?.width, looks?.text != text || looks?.width != width else { return true }
        looks = (text, width)
        beside.width = width
        return await engrave()
    }

    private func engrave() async -> Bool {
        guard let read, let looks else { return true }
        let notes = await DraftEngraver.engrave(read.notes.documents, plain: read.lanes.plain && read.rows.count == 1 && byHand == nil, width: looks.width)
        // Other notes came, or the sheet changed, meanwhile: another call shows it.
        guard let now = self.looks, looks == now, let last = self.read, last.notes == read.notes else { return true }
        guard let notes else { return false }
        drawn = (notes, last, looks.text)
        tell()
        return true
    }

    private func tell() {
        guard let (notes, read, size) = drawn else { return }
        let rows = read.notes.rows.compactMap { notes in read.rows.first { $0.variant == notes.variant }?.shown(notes, edited: byHand?.marked ?? [], text) }
        sheet.show(DraftSheetShown(notes: notes, rows: rows, beside: beside.shown, open: read.lanes.written.inPiece == nil ? "" : text["polkaDraft.open"],
                                   editing: byHand == nil ? "" : read.chosen ?? "", text: size))
    }
}
