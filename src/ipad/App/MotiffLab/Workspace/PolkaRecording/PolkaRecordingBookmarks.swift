import Foundation

/// What the bookmarks and «Запись и вы» ask of the recording's screen (PolkaRecordingSession).
@MainActor
protocol PolkaRecordingPlacing: AnyObject {
    /// Why the sound cannot be put anywhere; nil when it can.
    var soundWaits: String? { get }
    /// The cursor to a moment, brought into view.
    func place(at moment: Int)
    /// A whole segment gave way to another one: told, with the way back.
    func tellTaken(_ segment: RecordingSegment?)
    func show(_ notice: PolkaSessionNotice)
    /// The sound did not start: something else holds the iPad's audio.
    func tellBusy()
}

/// The recording's bookmarks (kit rules, «Запись: участок и закладки»; behavior.ru.md, the same; canvas ZV-29, ZV-32 to ZV-34): each a
/// saved segment, or with no end a mark at a point, numbered in the order of the recording. The list is music-core's, read and written
/// by the keeper alone (`RecordingWorkKeeper`), the segment the player's; here is what the musician does with them: one chosen, the
/// neighbour chosen, the segment kept by its flag and named at its place, its edges moved, a bookmark renamed, deleted and brought back.
@MainActor
final class PolkaRecordingBookmarks: ObservableObject {
    typealias Entry = RecordingWorkAnswer.Segment

    /// The bookmark whose name is typed at its place (PolkaRecordingNameField).
    @Published private(set) var naming: Entry?
    /// The bookmark whose edges move with the segment's, until music-core has kept them.
    @Published private var led: Entry?
    /// The bookmark last deleted, for its notice's «Вернуть».
    private var removed: Entry?
    /// The whole segment last taken off, for the same.
    private var taken: RecordingSegment?
    private let piece: OpenPiece
    private let settings: RecordingWorkKeeper
    private let player: RecordingPlayer
    private let text: UIText
    weak var screen: PolkaRecordingPlacing?

    init(piece: OpenPiece, settings: RecordingWorkKeeper, player: RecordingPlayer, text: UIText) {
        self.piece = piece
        self.settings = settings
        self.player = player
        self.text = text
    }

    // MARK: - The list

    /// The bookmarks in the order of the recording; none until they are read. One whose edge is being moved is where the segment is.
    var entries: [Entry] {
        let kept = settings.work?.segments ?? []
        guard let led, let now = player.segment else { return kept }
        return kept.map { entry in
            guard entry.id == led.id else { return entry }
            return Entry(id: entry.id, name: entry.name, startMs: now.start, endMs: now.end, createdAt: entry.createdAt)
        }
    }

    /// The bookmark the segment is; nil for a segment not kept.
    var current: Entry? {
        if let led { return entries.first { $0.id == led.id } }
        return settings.work?.saved(as: player.segment, length: player.length)
    }

    /// Why no bookmark can be put, named or deleted: what the piece keeps of the recording could not be read. Nil when they can, and on a
    /// piece opened only to read, whose screen says why as one is tried (`OpenPiece.triesChange`).
    var keepsNothing: String? {
        settings.work == nil ? text["polkaRecording.saved.unread"] : nil
    }

    /// Why the flag cannot act: the sound, the piece, or a segment whose end is open.
    var flagWaits: String? {
        if let waits = screen?.soundWaits ?? keepsNothing { return waits }
        return player.segment?.end == nil ? text["polkaRecording.segment.endUnset"] : nil
    }

    // MARK: - Chosen

    /// A bookmark touched in the list or over the wave: its segment is the segment with the cursor at its start, a mark takes the cursor
    /// to its point. A sound that plays goes on from there; nothing starts by itself.
    func choose(_ entry: Entry) {
        guard let screen, screen.soundWaits == nil else { return }
        guard let segment = entry.segment else { return screen.place(at: entry.startMs) }
        let before = player.segment
        letEdgesGo()
        player.hold(segment: segment)
        if let start = player.segment?.start { screen.place(at: start) }
        screen.tellTaken(before)
    }

    /// The bar's arrows: the bookmark after or before the cursor; nothing where there is none.
    func chooseNeighbour(after: Bool) {
        if let entry = neighbour(after: after) { choose(entry) }
    }

    func neighbour(after: Bool) -> Entry? {
        let entries = entries, cursor = player.heard
        // Within the bookmark chosen the neighbours are that one's, wherever in it the sound is.
        let chosen = current.flatMap { chosen in
            chosen.segment?.range?.contains(Double(cursor)) == true ? entries.firstIndex { $0.id == chosen.id } : nil
        }
        return Self.neighbour(of: chosen, cursor: cursor, in: entries, after: after).map { entries[$0] }
    }

    /// Which of the bookmarks, in their order, an arrow goes to: the one beside the `chosen`, else the nearest that starts after the
    /// cursor or before it. Nil where there is none on that side. A mark within the chosen one leaves it chosen, so it is a neighbour
    /// only on its own side of the cursor: the arrows go through such marks and on.
    nonisolated static func neighbour(of chosen: Int?, cursor: Int, in entries: [Entry], after: Bool) -> Int? {
        func ahead(_ index: Int) -> Bool { after ? entries[index].startMs > cursor : entries[index].startMs < cursor }
        let found = entries.indices.filter { index in
            guard let chosen else { return ahead(index) }
            return entries[index].isMark ? ahead(index) : after ? index > chosen : index < chosen
        }
        return after ? found.first : found.last
    }

    // MARK: - The flag and the name

    /// The flag over the segment and in the bar: keeps the segment, its name asked at its place at once, or takes the bookmark out, with
    /// the way back.
    func toggle() {
        if let current { return remove(current) }
        guard flagWaits == nil, let segment = player.segment, piece.triesChange() else { return }
        Task { await keep(segment) }
    }

    /// The segment kept with no name, which may be left so. It stays the segment as music-core holds it.
    func keep(_ segment: RecordingSegment) async {
        guard let made = await settings.add(start: segment.start, end: segment.end, name: nil) else { return tellNotKept() }
        guard player.segment == segment, settings.work?.segments.contains(where: { $0.id == made.id }) == true else { return }
        player.hold(segment: made.segment)
        naming = made
    }

    /// «Переименовать»: the bookmark is chosen, so its place shows, and its name is typed there.
    func rename(_ entry: Entry) {
        guard piece.triesChange() else { return }
        choose(entry)
        naming = entry
    }

    /// The field is done with: the bookmark has the name typed, an empty one is none.
    func name(_ typed: String) {
        guard let entry = naming else { return }
        naming = nil
        let name = LibraryShelf.clean(typed)
        guard name != entry.name else { return }
        Task { if await settings.rename(entry, to: name) == nil { tellNotKept() } }
    }

    // MARK: - The edges

    /// An edge of the segment is about to move: the bookmark that the segment is, if it is one, goes with it.
    func leadEdges() {
        led = current
    }

    /// The segment is another one from now on, or the edge went back.
    func letEdgesGo() {
        if led != nil { led = nil }
    }

    /// The edge stands: the bookmark that went with it is kept so. An edge moved again meanwhile leaves the bookmark to that call.
    func keepEdges() {
        guard let led, let segment = player.segment else { return }
        guard led.segment?.within(player.length) != segment else { return letEdgesGo() }
        guard piece.triesChange() else { return letEdgesGo() }
        Task {
            let kept = await settings.move(led, to: segment)
            if self.led?.id == led.id, player.segment == segment {
                // As music-core holds it, which knows the length to a millisecond of its own.
                if let held = kept?.segments.first(where: { $0.id == led.id })?.segment { player.hold(segment: held) }
                self.led = nil
            }
            if kept == nil { tellNotKept() }
        }
    }

    // MARK: - Deleted, with the way back

    /// A bookmark deleted at once, told with «Вернуть» (kit rules, «Сообщение»). Its segment stays the segment.
    func remove(_ entry: Entry) {
        guard piece.triesChange() else { return }
        Task { await drop(entry) }
    }

    func drop(_ entry: Entry) async {
        let words = described(entry)
        guard let gone = await settings.remove(entry)?.removed else { return tellNotKept() }
        letEdgesGo()
        if naming?.id == gone.id { naming = nil }
        (removed, taken) = (gone, nil)
        screen?.show(PolkaSessionNotice(text: text["polkaRecording.bookmark.removed"], detail: words, bringsBack: true))
    }

    /// «Вернуть»: the bookmark deleted is back as it was, under its id, or the segment taken off is the segment again.
    func bringBack() {
        defer { (removed, taken) = (nil, nil) }
        guard let entry = removed else { return taken.map { player.hold(segment: $0) } ?? () }
        Task { if await settings.restore(entry) == nil { tellNotKept() } }
    }

    /// A whole segment was taken off: the way back is to it now.
    func tookOff(_ segment: RecordingSegment) {
        (removed, taken) = (nil, segment)
    }

    /// music-core kept nothing of what was asked: said, with what to do; on a piece opened only to read its screen says it.
    private func tellNotKept() {
        guard !settings.readOnly else { return }
        screen?.show(PolkaSessionNotice(text: text["polkaRecording.saved.told.failed"],
                                        detail: keepsNothing ?? text["polkaRecording.saved.told.failed.more"]))
    }

    // MARK: - The words

    /// A bookmark's place in the order of the recording, from 1.
    func number(of entry: Entry) -> Int {
        (entries.firstIndex { $0.id == entry.id } ?? 0) + 1
    }

    /// A bookmark by its number and name, «2 дальше», or its number alone.
    func called(_ entry: Entry) -> String {
        [String(number(of: entry)), entry.name].compactMap { $0 }.joined(separator: " ")
    }

    /// A bookmark with where it stands, «2 дальше, 0:06,6–0:11,6», a mark with its point.
    func described(_ entry: Entry) -> String {
        let time = entry.endMs.map { PolkaWaveLabels.span(from: entry.startMs, to: $0, text) } ?? PolkaWaveLabels.exact(entry.startMs, text)
        return text.format("polkaRecording.saved.described", called(entry), time)
    }

    /// What a touch of a bookmark does, in VoiceOver's words.
    func touchWords(of entry: Entry) -> String {
        text.format(entry.isMark ? "polkaRecording.saved.goto" : "polkaRecording.saved.choose", described(entry))
    }
}
