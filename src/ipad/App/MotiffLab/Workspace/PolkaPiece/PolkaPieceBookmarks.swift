import Combine
import Foundation

/// A bookmark as the list, the notices and the name's dialog have it (canvas NT-05, #1440): the own phrase or part it lies
/// over, the name shown and the bars.
struct PolkaBookmarkEntry: Identifiable, Equatable {
    let bookmark: Bookmark
    /// The own phrase or part the place is exactly; nil for any other place.
    let own: PhrasePlace?
    let address: BarSpan

    var id: String { bookmark.id }

    /// The bookmark's own name, else its phrase's; "" for none.
    var name: String { bookmark.named ? bookmark.title : own?.name ?? "" }

    /// The number stands at phrases and their parts alone, and is the phrase's.
    var number: String? { own?.number }

    /// What VoiceOver says of it: «Фраза 2, тема, такты 5–8», «трудный поворот, такты 32–34».
    func spoken(_ text: UIText) -> String {
        [own?.kind(text) ?? "", name, address.words(text)].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    /// What is told as it is taken out: «Фраза 2 убрана из закладок», «Часть 3б убрана из закладок», «10–12: убрано из закладок».
    func removed(_ text: UIText) -> PolkaSessionNotice {
        if let own { return PolkaSessionNotice(text: text.format("polkaPiece.bookmark.removed.phrase", own.kind(text)), offer: .putBookmarkBack) }
        func words(_ place: String) -> String { text.format("polkaPiece.bookmark.removed", place) }
        return PolkaSessionNotice(text: words(name.isEmpty ? address.text : name), spoken: name.isEmpty ? words(address.words(text)) : nil,
                                  offer: .putBookmarkBack)
    }
}

/// A place that is no own phrase, asked a name of: named, it is in the bookmarks (behavior.ru.md, «Закладки у нот»).
struct PolkaPlaceNaming: Equatable {
    let ticks: Range<Double>
    let address: BarSpan
    /// Its bookmark and the name it has; nil and "" where it has none.
    var bookmark: String?
    var name = ""
}

/// The musician's bookmarks on the piece screen (kit rules, «Экран нот»; canvas NT-02…NT-06; #1440): any place put in with the
/// shelf's flag and taken out without a question, told with «Вернуть»; a place named; a row of the list taken in work. The
/// bookmarks themselves are `kept`'s, through music-core; this asks and tells, and draws their flags and names in the notes. A phrase's
/// boundary moves the bookmarks beside it in music-core, so they are read again with the phrases.
@MainActor
final class PolkaPieceBookmarks {
    /// The bookmarks: what the flag, the map and the list show.
    let kept = ContentsController()
    private let score: ScoreController
    private let player: Player
    private let text: UIText
    private weak var told: PolkaTold?
    private var following: AnyCancellable?
    private var flipping = false

    init(score: ScoreController, player: Player, text: UIText) {
        self.score = score
        self.player = player
        self.text = text
    }

    /// The flags in the notes follow the bookmarks, and the bookmarks the phrases' edits; `told` shows the notices. Once, from the session's `wire`.
    func wire(told: PolkaTold) {
        self.told = told
        kept.changed = { [weak self] shelf in
            guard let self else { return }
            score.marksModel.showBookmarks(shelf, names: placeNames)
        }
        following = score.selectionModel.$phrases.map { $0?.state }.removeDuplicates().dropFirst().sink { [weak self] _ in
            Task { await self?.kept.reread() }
        }
    }

    /// The list's rows, from the piece's start.
    var entries: [PolkaBookmarkEntry] { (kept.shelf?.inScoreOrder ?? []).map(entry) }

    /// The places the musician named that are no own phrase or part: each stands in the notes by its name, with no number (#1433).
    var placeNames: [PlaceNameSign] {
        entries.filter { $0.bookmark.named && $0.own == nil }.map { entry in
            PlaceNameSign(id: entry.id, place: entry.bookmark.ticks, name: entry.name,
                          spoken: text.format("polkaPiece.placeNamed", entry.name, entry.address.words(text)))
        }
    }

    private func entry(_ bookmark: Bookmark) -> PolkaBookmarkEntry {
        let (whole, beats) = (bookmark.onset..<max(bookmark.end, bookmark.onset), player.barBeats)
        let own = score.selectionModel.phrases.flatMap { $0.place(lying: whole) ?? $0.place(selected: bookmark.ticks) }
        return PolkaBookmarkEntry(bookmark: bookmark, own: own, address: own?.address(in: beats)
            ?? beats.address(of: whole, bars: bookmark.firstBar...max(bookmark.lastBar, bookmark.firstBar)))
    }

    private func bookmarks(over place: ScoreSelection) -> [Bookmark] {
        kept.shelf?.bookmarks(over: place.onset..<place.end) ?? []
    }

    /// The name the musician gave the place itself; nil for a place bookmarked without one, or not at all.
    func name(of place: ScoreSelection) -> String? {
        bookmarks(over: place).first { $0.named }?.title
    }

    /// The flag of the shelf's place: with no bookmark there it puts one, else takes it out. Put where one was just taken
    /// out, that one comes back with its name. A press while the one before is not answered yet does nothing.
    func flip(_ place: ScoreSelection) async {
        guard !flipping else { return }
        flipping = true
        defer { flipping = false }
        let over = bookmarks(over: place)
        if !over.isEmpty {
            await takeOut(over)
        } else if kept.takenFrom == place.onset..<place.end {
            await bringBack()
        } else {
            await kept.add(place.onset..<place.end)
        }
    }

    /// «Удалить» of a row: the bookmark goes, the place and its phrase stay.
    func remove(_ entry: PolkaBookmarkEntry) {
        Task { await takeOut([entry.bookmark]) }
    }

    private func takeOut(_ bookmarks: [Bookmark]) async {
        guard let first = bookmarks.first.map(entry), await kept.remove(bookmarks) else { return }
        told?.show(first.removed(text))
    }

    /// «Вернуть»: what was taken out last, with its name.
    func putBack() {
        guard !flipping else { return }
        flipping = true
        Task {
            await bringBack()
            flipping = false
        }
    }

    private func bringBack() async {
        told?.close(offering: .putBookmarkBack)
        await kept.putBack()
    }

    /// A row touched: its place taken in work, a new place as any other, and shown in the notes; the list stays.
    func choose(_ ticks: Range<Double>) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        Task {
            await score.select(ticks.lowerBound, ticks.upperBound, replaces: true)
            await score.reveal(ticks.lowerBound)
        }
    }

    // MARK: - Names

    /// What «Назвать» asks of the chosen place: the phrase's own name, or the name of a place that is none.
    func asking(_ place: ScoreSelection) -> PolkaPieceDialog {
        let ticks = place.onset..<place.end
        if let own = score.selectionModel.phrases?.place(selected: ticks) { return .name(own) }
        if let bookmark = bookmarks(over: place).first { return renaming(entry(bookmark)) }
        return .place(PolkaPlaceNaming(ticks: ticks, address: place.address(in: player.barBeats)))
    }

    /// What «Переименовать» of a row asks: the name the row shows, the phrase's where the bookmark has none of its own.
    func renaming(_ entry: PolkaBookmarkEntry) -> PolkaPieceDialog {
        if let own = entry.own, !entry.bookmark.named { return .name(own) }
        return .place(PolkaPlaceNaming(ticks: entry.bookmark.ticks, address: entry.address, bookmark: entry.id, name: entry.name))
    }

    /// The name given: a place with no bookmark is put in under it, "" takes the name of one away.
    func name(_ asked: PolkaPlaceNaming, _ name: String) {
        guard name != asked.name else { return }
        Task {
            var done = false
            if let id = asked.bookmark { done = await kept.rename(id, name) } else { done = await kept.add(asked.ticks, name: name) }
            guard done else { return }
            told?.show(PolkaSessionNotice(text: name.isEmpty ? text["polkaPiece.name.gone"] : text.format("polkaPiece.name.done", name)))
        }
    }
}
