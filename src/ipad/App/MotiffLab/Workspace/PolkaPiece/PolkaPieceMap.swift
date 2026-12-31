import SwiftUI

/// The notes' map over the shelf (kit rules, «Карта пьесы»; canvas NT-07, NT-08, IN-19, IN-20): the shared PolkaMap with the piece in
/// ticks, divided by the musician's own phrases or, as «Стр. | Фразы» at its left end is chosen (PolkaPieceLeafToggle), by the pages.
/// It reads what is drawn on it from its owners and draws it again only when that changes; what moves with the sheet is
/// `PolkaPieceMapFrame`'s, the cursor `PolkaPieceMapCursor`'s.
struct PolkaPieceMap: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var leafing: PolkaPieceLeafing
    @ObservedObject var selection: SelectionModel
    @ObservedObject var doubts: ScoreDoubts
    @ObservedObject var bookmarks: ContentsController
    @ObservedObject var wayBack: PolkaWayBack
    @ObservedObject var standing: PolkaStandingTries

    init(session: PolkaPieceSession) {
        self.session = session
        leafing = session.phrases.leafing
        selection = session.score.selectionModel
        doubts = session.score.doubts
        bookmarks = session.phrases.bookmarks.kept
        wayBack = session.wayBack
        standing = session.tools.drafts.standing
    }

    var body: some View {
        PolkaPieceMapFrame(session: session, sheet: session.score.drawnPlaces.sheet, score: session.score, byPages: leafing.by == .pages,
                           leading: leafing.choosable ? PolkaPieceLeafToggle.room : PolkaMapMeasure.inset, place: selection.selection, what: what,
                           doubts: doubts.bars, unread: doubts.unread)
            .overlay(alignment: .bottomLeading) { PolkaPieceLeafToggle(leafing: leafing, text: session.text) }
    }

    var what: PolkaMapPicture.What {
        var what = PolkaMapPicture.What()
        let units = selection.phrases?.units ?? []
        what.hand = leafing.by == .phrases
        what.sections = what.hand ? Self.sections(units) : Self.sections(pages: leafing.starts, end: session.pieceEnd)
        what.inset = what.hand ? PolkaMapMeasure.phraseInset : PolkaMapMeasure.pageInset
        what.place = selection.selection.map { $0.onset..<$0.end }
        what.left = wayBack.leads?.place?.ticks
        what.tries = standing.tries.map(\.ticks)
        what.flags = bookmarks.shelf?.bookmarks.map(\.onset) ?? []
        what.bars = Self.bars(session.player.barBeats.bars, phrases: what.hand ? units : [])
        return what
    }

    nonisolated static func sections(_ phrases: [PhraseUnit]) -> [PolkaMapPicture.Section] {
        phrases.map { .init(number: $0.number, name: $0.name, span: $0.selectableOnset..<$0.selectableEnd, parts: $0.parts.dropFirst().map(\.onset)) }
    }

    /// The pages by where each starts; none before the piece's end is known. One with no notes of its own has no bracket.
    nonisolated static func sections(pages starts: [Double], end: Double) -> [PolkaMapPicture.Section] {
        starts.enumerated().compactMap { index, start in
            let next = index + 1 < starts.count ? starts[index + 1] : end
            return next > start ? .init(number: index + 1, span: start..<next) : nil
        }
    }

    /// The bars numbered on the grown map: where each phrase starts but the piece itself, then every tenth past the phrases.
    nonisolated static func bars(_ bars: [BarBeats.Bar], phrases: [PhraseUnit]) -> [PolkaMapPicture.Bar] {
        let marked = phrases.map(\.end).max() ?? -.infinity
        let opens = bars.first?.start ?? 0
        return phrases.filter { $0.onset > opens }.map { .init(number: $0.startBar, at: $0.onset) }
            + bars.filter { $0.start > marked && $0.number > 0 && $0.number % PolkaMapMeasure.barEvery == 0 }.map { .init(number: $0.number, at: $0.start) }
    }
}

/// The notes' picture on their map: the piece, and over it what the reading of its PDF left in doubt. Equal while both are.
private struct PolkaPieceMapPicture: View, Equatable {
    let track: PolkaMapTrack
    let grown: Bool
    let what: PolkaMapPicture.What
    let doubts: [CheckShelf.DoubtfulBar]
    let unread: [ScoreDoubts.Unread]

    var body: some View {
        PolkaMapPicture(track: track, grown: grown, what: what)
            .overlay { PolkaStripDoubts(track: track, grown: grown, bars: doubts, unread: unread) }
    }
}

/// The map as the sheet moves: the frame, and the words of what shows, on the plate over the finger and for VoiceOver.
private struct PolkaPieceMapFrame: View {
    let session: PolkaPieceSession
    @ObservedObject var sheet: SheetInView
    @ObservedObject var score: ScoreController
    let byPages: Bool
    let leading: CGFloat
    let place: ScoreSelection?
    let what: PolkaMapPicture.What
    let doubts: [CheckShelf.DoubtfulBar]
    let unread: [ScoreDoubts.Unread]

    var body: some View {
        let shown = session.pieceEnd > 0 ? sheet.shown : nil
        PolkaMap(length: max(session.pieceEnd, 1), shown: shown?.stretch, leading: leading, trailing: PolkaMapMeasure.inset,
                 words: words(shown?.lines), identifier: "ml-map", lead: session.sheet.lead,
                 step: step) { track, grown in
            PolkaPieceMapPicture(track: track, grown: grown, what: what, doubts: doubts, unread: unread)
        } cursor: { track, grown in
            PolkaPieceMapCursor(player: session.player, track: track, grown: grown)
        }
    }

    /// A screen on or back for VoiceOver: a turn of the pages, or the stretch beside.
    private func step(later: Bool) {
        if score.turnsPages { return session.turn(later ? 1 : -1) }
        guard let shown = sheet.shown?.stretch else { return }
        let width = shown.upperBound - shown.lowerBound
        let start = min(max(shown.lowerBound + (later ? width : -width), 0), max(session.pieceEnd - width, 0))
        session.sheet.lead(to: start..<(start + width))
    }

    private func words(_ lines: Range<Double>?) -> PolkaMapWords {
        let text = session.text, beats = session.player.barBeats
        let bars = lines.flatMap(beats.address(of:))?.bars
        let pages = score.pages
        let plate = byPages && pages.count > 0
            ? text.format("polkaPdf.page", PolkaPdfSession.numbers(first: pages.first, last: pages.last))
            : bars.map { BarSpan(bars: $0).text } ?? ""
        let value = Self.value(bars: bars, piece: session.pieceBars, place: place?.address(in: beats), text: text)
            + PolkaStandingTries.where(what.tries, phrases: session.score.selectionModel.phrases?.units ?? [], beats: beats, text: text)
        return PolkaMapWords(name: text["polkaPiece.strip"], value: (value + (pages.count > 0 ? [session.pagesInView] : [])).joined(separator: ". "), plate: plate)
    }

    /// What VoiceOver hears of the map: the bars on the screen of the piece's, and the place.
    nonisolated static func value(bars: ClosedRange<Int>?, piece: ClosedRange<Int>?, place: BarSpan?, text: UIText) -> [String] {
        var said: [String] = []
        if let bars, let piece {
            said.append(text.format("polkaPiece.strip.inView", barsText(bars.lowerBound, bars.upperBound, text), String(piece.upperBound)))
        }
        said.append(place.map { text["polkaPiece.strip.place"] + ", " + $0.words(text) } ?? text["polkaPiece.strip.noPlace"])
        return said
    }
}

/// The cursor on the map: it alone is drawn again with each position the sound reports.
private struct PolkaPieceMapCursor: View {
    @ObservedObject var player: Player
    let track: PolkaMapTrack
    let grown: Bool

    var body: some View {
        PolkaMapCursor(track: track, at: player.tick, grown: grown)
    }
}
