import Foundation

/// A place of the piece that stands beside another: its stretch of the piece, the musician's own phrase or part it is, if it is
/// one, and its address, nil before the piece's beats are read.
struct PolkaPlaceBeside: Equatable, Sendable {
    let ticks: Range<Double>
    let own: PhrasePlace?
    let address: BarSpan?

    @MainActor
    init(_ ticks: Range<Double>, in session: PolkaPieceSession) {
        self.init(ticks, phrases: session.score.selectionModel.phrases, beats: session.player.barBeats)
    }

    init(_ ticks: Range<Double>, phrases: PiecePhrases?, beats: BarBeats) {
        self.ticks = ticks
        own = phrases?.place(lying: ticks)
        address = own?.address(in: beats) ?? beats.address(of: ticks)
    }

    /// What selects it.
    var span: Range<Double> { own?.span ?? ticks }

    /// «Фраза 2, ответ, такты 4–8», «такты 16–23».
    func spoken(_ text: UIText) -> String {
        [own?.kind(text), own?.name, address?.words(text)].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
    }

    /// The two: «Фразы 2 и 5», «Части 2а и 2б», «2 и 3б», or «Два места» where one is no phrase of the musician's.
    static func title(_ places: [PolkaPlaceBeside], _ text: UIText) -> String {
        let own = places.compactMap(\.own)
        guard own.count == places.count else { return text["polkaPiece.compare.title.places"] }
        let parts = own.filter { $0.part != nil }.count
        return text.format("polkaPiece.compare.title.\(parts == 0 ? "phrases" : parts == own.count ? "parts" : "mixed")", own.map(\.number))
    }
}
