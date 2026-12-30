import Foundation

/// A place the next question is about, or one «+» offers to attach (canvas NT-14, NT-15), as the panel names it: the musician's
/// own name, or «Фраза 2», «Часть 3б», with its bars; any other place by its bars.
struct PolkaAttachedPlace: Identifiable, Equatable {
    let ticks: Range<Double>
    let shown: PolkaPanelPlace
    /// The name the musician gave it, itself, its phrase or its bookmark; nil for none.
    let given: String?

    var id: Range<Double> { ticks }
}

/// The places of one question in the open piece's words. Holds nothing: which are attached is `AssistantDesk.places`'.
@MainActor
struct PolkaAskedPlaces {
    let session: PolkaPieceSession

    init(_ session: PolkaPieceSession) {
        self.session = session
    }

    private var attached: [Range<Double>] { session.tools.assistant.desk.places.attached }
    private var phrases: PiecePhrases? { session.score.selectionModel.phrases }
    private var bookmarks: [Bookmark] { session.phrases.bookmarks.kept.shelf?.inScoreOrder ?? [] }

    /// Those attached; none: the whole piece.
    var places: [PolkaAttachedPlace] { attached.map(place) }

    /// The musician's phrases and their parts that are not attached, in the piece's order.
    var freePhrases: [PolkaAttachedPlace] {
        PolkaPhraseMap.rows(phrases).filter { !attached.contains($0.ticks) && !attached.contains($0.span) }.map { place($0.ticks) }
    }

    /// The bookmarks that are not attached, in the piece's order; a place an older piece has two over stands once.
    var freeBookmarks: [PolkaAttachedPlace] {
        let free = bookmarks.filter { $0.onset < $0.end && !attached.contains($0.onset..<$0.end) && !attached.contains($0.ticks) }.map { $0.onset..<$0.end }
        return free.enumerated().filter { free.firstIndex(of: $1) == $0 }.map { place($1) }
    }

    func place(_ ticks: Range<Double>) -> PolkaAttachedPlace {
        let own = phrases.flatMap { $0.place(lying: ticks) ?? $0.place(selected: ticks) }
        let named = bookmarks.first { $0.named && ($0.onset..<$0.end == ticks || $0.ticks == ticks) }?.title
        let beats = session.player.barBeats
        let address = own?.address(in: beats) ?? beats.address(of: ticks) ?? BarSpan(1, 1)
        let words = PlaceName.of(own, at: address, titled: true, named: named, session.text)
        return PolkaAttachedPlace(ticks: ticks, shown: PolkaPanelPlace(words, spokenBars: address.words(session.text)),
                               given: own.flatMap { $0.name.isEmpty ? nil : $0.name } ?? named)
    }
}
