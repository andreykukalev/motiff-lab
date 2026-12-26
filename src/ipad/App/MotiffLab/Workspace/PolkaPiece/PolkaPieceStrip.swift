import SwiftUI

/// The notes' whole-piece strip (kit rules, «Лист на пюпитре»; canvas PS-01…PS-03, IN-19…IN-20b, P-01; brief 6.8.4 item 13), in the
/// shared PolkaStrip; PolkaPieceStripLine is its line and PolkaPieceTrack draws it. By «Стр.» of «Стр. | Фразы» (PolkaPieceLeafing), which stands
/// at the thin line's left, it is of the pages, thin or open. By «Фразы», thin, it is the map alone:
/// the piece as a `control-border` line to its end with a tick, the musician's
/// own phrases as pencil segments with their numbers and their parts as thin divisions, the place as an `edge` line, the
/// stretch in view and the one red cursor; open, the phrases as cells, the place's lit and the
/// one with the cursor outlined in pencil, the stretch in view as a window; after the last boundary the piece is
/// unmarked (`PiecePhrases.unmarked`), the plain line alone to the end, with no number and no words (Andrei's answer
/// of 22.12; brief 4.3.18). Over the open line
/// the place's name and bars, or the pages in view, and the cursor's bar (or «Вернуться к курсору · такт N» in their place while the cursor
/// is out of sight), the pages in view with the buttons that turn them, and one action in the right slot
/// (PolkaStripOffer: «С начала пьесы» and «Вернуть прежнее» as the piece opened, «Выбрать фразу N» or «Выбрать строку
/// N–M» for «Место не выбрано», else what the phrases offer: «Выбрать часть 3б», «Разделить здесь»). A touch of
/// the open line brings the page or the phrase under it, a finger led along it, thin or open, the page it is lifted at,
/// never the cursor or the place (E-strip-3, E-leaf-8). The line ends with the pages in view, «Фразы», which opens the
/// phrases' panel (canvas C-07; PolkaPhrasesPanel), and «Вся пьеса» (PolkaWholePiece). The page is told how far the open
/// strip covers the notes, and keeps the cursor's line out from under it (ipad-page/page-foot.ts).
/// While a label is walked and the place is the walk's (kit «Метки приёмов», «Идти по метке»; canvas T-04;
/// `PolkaPieceLabelsModel.heldWalk`), the line is the label by hand and the place's bars, «К списку» stands before it and
/// the right slot offers «Следующее место с меткой» with where it is, in place of what the phrases offer; no «N из M».
struct PolkaPieceStrip: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var player: Player
    @ObservedObject var selection: SelectionModel
    @ObservedObject var score: ScoreController
    /// Why the strip is open: what it offers follows it (PolkaStripOffer).
    @ObservedObject var opening: PolkaStripModel
    /// The walk along a label and the place after it.
    @ObservedObject var labels: PolkaPieceLabelsModel
    /// Observed for what the strip offers of the phrases, which follows where it last jumped (`PolkaPiecePhrases.cue`).
    @ObservedObject var ownPhrases: PolkaPiecePhrases
    /// Whether the line shows the pages or the phrases.
    @ObservedObject var leafing: PolkaPieceLeafing
    /// The piece as it was left and its way back, and what «Место не выбрано» offers.
    @ObservedObject var asLeft: PolkaPieceAsLeft
    @ObservedObject var noPlace: PolkaNoPlaceOffer
    /// What of the notes read from a PDF is in doubt.
    @ObservedObject var doubts: ScoreDoubts
    @ObservedObject private var pageViews = PageViewModel.shared
    /// «Фразы»: opens the panel of the musician's phrases.
    let phrases: () -> Void
    /// «Вся пьеса»: shows the whole piece over the notes.
    let whole: () -> Void
    /// The ways out of the piece a label's walk gives: its list, a place of another piece; nil with no library behind.
    let links: PolkaLabelLinks?

    init(session: PolkaPieceSession, links: PolkaLabelLinks? = nil, phrases: @escaping () -> Void, whole: @escaping () -> Void) {
        self.session = session
        self.phrases = phrases
        self.whole = whole
        self.links = links
        labels = session.labels
        player = session.player
        selection = session.score.selectionModel
        score = session.score
        opening = session.strip
        ownPhrases = session.phrases
        leafing = session.phrases.leafing
        asLeft = session.offers.asLeft
        noPlace = session.offers.noPlace
        doubts = session.score.doubts
    }

    private var text: UIText { session.text }

    var body: some View {
        let shown = words
        let pages = self.pages
        let walk = links == nil ? nil : session.labels.heldWalk
        let offer = walk == nil ? self.offer : nil
        PolkaStrip(model: session.strip, name: text[byPages ? "polkaPiece.strip.ofPages" : "polkaPiece.strip"],
                   value: shown.spoken(pages: pages == nil ? "" : session.pagesInView),
                   hint: text["polkaPiece.strip.open"], close: text["polkaPiece.strip.close"],
                   line: walk.map { PolkaStripLine(name: $0.label, place: shown.line.place) } ?? line(shown.line),
                   leading: walk.map(toList), pages: pages, cue: cue, actions: walk.map(walkActions) ?? actions(offer),
                   last: [PolkaStripAction(title: text["polkaPiece.phrases"], symbol: .icon(.phrases), look: .quiet, perform: phrases),
                          PolkaStripAction(title: text["polkaPiece.whole"], symbol: .icon(.whole), look: .quiet, perform: whole)],
                   step: { later in session.turn(later ? 1 : -1) }, covers: covers,
                   inset: leafing.choosable ? PolkaPieceLeafToggle.room : PolkaSpace.xxl) { open in
            line(open: open)
        }
        .overlay(alignment: .bottomLeading) { if !opening.isOpen { PolkaPieceLeafToggle(leafing: leafing, text: text) } }
        // «Разделить здесь» shows on the sheet where the part's boundary would stand, while the open strip offers it.
        .onChange(of: opening.isOpen ? splitAt(offer) : nil) { _, tick in session.score.phraseSigns.showSplit(at: tick) }
        // The app opened the strip, so VoiceOver, whose finger is elsewhere, is told what it says and offers.
        .onChange(of: walk == nil ? told(line(shown.line), actions(offer)) : nil, initial: true) { _, words in
            if let words { UIAccessibility.post(notification: .announcement, argument: words) }
        }
    }

    /// What VoiceOver is told as the app opens the strip (`PolkaStripOffer.told`).
    private func told(_ line: PolkaStripLine, _ actions: [PolkaStripAction]) -> String? {
        PolkaStripOffer.told(strip: opening.opening, standsAsLeft: asLeft.left != nil, noPlace: noPlace.offer, line: line.spoken,
                             action: actions.first.map { $0.spoken ?? $0.title })
    }

    /// How far the open strip covers the notes now, told to the page.
    private func covers(_ height: CGFloat) {
        Task { await session.score.scorePage.send(.stripFoot, ["height": Double(height)]) }
    }

    /// What the right slot offers now.
    private var offer: PolkaStripOffer? {
        PolkaStripOffer.of(strip: opening.opening, noPlace: noPlace.offer, bringsBack: asLeft.before != nil, awayFromStart: asLeft.awayFromStart,
                           jumped: ownPhrases.jumpedAway != nil, cue: ownPhrases.cue)
    }

    private func splitAt(_ offer: PolkaStripOffer?) -> Double? {
        if case .phrase(.split(_, let tick))? = offer { return tick }
        return nil
    }

    /// The open strip's line: the place by the own phrase or part it is («фраза 5», or its name), its bars and the
    /// cursor's; as the piece opened, «Как вы оставили · фраза 4 · 16–19 · курсор 17.2» while it stands so (canvas F-08,
    /// F-13); for «Место не выбрано» those words, and with nothing to choose how to choose a place (canvas PS-07); otherwise of the pages,
    /// those in view, «Страница 1 из 5», with the cursor (canvas IN-20b).
    private func line(_ line: PolkaStripLine) -> PolkaStripLine {
        if opening.opening == .held(.noPlace) {
            return PolkaStripLine(place: text["polkaPiece.strip.noPlace"], cursor: noPlace.offer == .nothing ? text["polkaPiece.strip.noPlace.how"] : nil)
        }
        var named = line
        if saysPages {
            named.place = session.openedPages
            named.placeSpoken = nil
            return named
        }
        named.name = ownPhrases.place?.hand(text)
        if let left = asLeft.left, let at = player.barBeats.at(left.cursor) {
            named.caption = text["polkaPiece.asLeft"]
            named.cursor = text.format("polkaPiece.asLeft.cursor", at.text)
            named.cursorSpoken = text.format("polkaPiece.asLeft.cursor.spoken", at.words(text))
        }
        return named
    }

    /// The open strip's line is of the pages: neither as the piece opened nor «Место не выбрано».
    private var saysPages: Bool { byPages && asLeft.left == nil && opening.opening != .held(.noPlace) }

    /// The offer as the right slot's button, with what it does.
    private func actions(_ offer: PolkaStripOffer?) -> [PolkaStripAction] {
        switch offer {
        case .fromStart?:
            return [PolkaStripAction(title: text["polkaPiece.fromStart"], symbol: .icon(.prev), perform: asLeft.toStart)]
        case .bringBack?:
            return [PolkaStripAction(title: text["polkaPiece.label.bringBack"], symbol: .icon(.undo), perform: asLeft.bringBack)]
        case .place(let place)?:
            let symbol: PolkaStripAction.Symbol = if case .line = place { .sign(.chooseLine) } else { .icon(.phrase) }
            return [PolkaStripAction(title: noPlace.title(place), spoken: noPlace.spoken(place), symbol: symbol) { noPlace.choose(place.ticks) }]
        case .phrase(let cue)?:
            return actions(cue)
        case nil:
            return []
        }
    }

    /// What the phrases offer (PolkaPhraseCue), each with what it does.
    private func actions(_ cue: PolkaPhraseCue) -> [PolkaStripAction] {
        switch cue {
        case .choose(let place):
            let title = place.chooseTitle(text)
            return [PolkaStripAction(title: title, spoken: text.format("polkaPiece.choose.spoken", title, place.address(in: player.barBeats).words(text)),
                                     symbol: .icon(.phrase)) { ownPhrases.choose(place) }]
        case let .split(place, tick):
            return [PolkaStripAction(title: text["polkaPiece.splitHere"],
                                     detail: PolkaPhraseCue.splitWords(place, at: tick, beats: player.barBeats, text: text),
                                     detailSpoken: PolkaPhraseCue.splitWords(place, at: tick, beats: player.barBeats, text: text, spoken: true),
                                     symbol: .sign(.split)) { ownPhrases.split(place, at: tick) }]
        }
    }

    /// «К списку» of a label's walk: the library's list of the label's places.
    private func toList(_ walk: PolkaLabelWalk) -> PolkaStripAction {
        PolkaStripAction(title: text["polkaPiece.label.toList"], spoken: text.format("polkaPiece.label.toList.spoken", walk.label),
                         symbol: .icon(.left), look: .quiet) { links?.list(walk.label) }
    }

    /// A label's walk in the strip's right slot: «Вернуть прежнее» while there is a place to bring back (kit «Метки
    /// приёмов»; brief 4.11.11: the place opened by a label is a new place), then «Следующее место с меткой» with
    /// where it is («27–30», for VoiceOver «такты 27–30», another piece's title before its bars); no next after the label's last place.
    private func walkActions(_ walk: PolkaLabelWalk) -> [PolkaStripAction] {
        var actions: [PolkaStripAction] = []
        if session.labels.walkBringsBack {
            actions.append(PolkaStripAction(title: text["polkaPiece.label.bringBack"], symbol: .icon(.undo), look: .quiet,
                                            perform: session.labels.bringBackFromWalk))
        }
        if let links, let next = labels.next {
            // Another piece's beats are not read here: its place goes by its bars.
            let address = next.bars.map { next.otherPiece == nil ? player.barBeats.address(of: next.place.ticks, bars: $0) : BarSpan(bars: $0) }
            func at(_ written: String?) -> String? {
                let words = [next.otherPiece, written].compactMap { $0 }
                return words.isEmpty ? nil : words.joined(separator: " · ")
            }
            actions.append(PolkaStripAction(title: text["polkaPiece.label.next"], detail: at(address?.text), detailSpoken: at(address?.words(text)),
                                            symbol: .icon(.mtag)) {
                session.labels.walkOn(open: links.open)
            })
        }
        return actions
    }

    /// The words of the strip from the models as they stand: the place (`SelectionModel`), what sounds, the cursor and
    /// the beats (`Player`), the stretch in view and the piece's bars (the session).
    private var words: PolkaStripWords {
        let beats = player.barBeats
        let place = selection.selection
        let sounding = player.selection
        let leads = place.flatMap { place in sounding.flatMap { $0.lowerBound < place.onset ? beats.address(of: $0) : nil } }
        return PolkaStripWords(place: place?.address(in: beats), sounds: leads,
                               repeating: player.cycle, cursor: .of(player.tick, in: sounding),
                               cursorAt: beats.at(player.tick), inView: session.inView.flatMap(beats.address(of:))?.bars,
                               piece: session.pieceBars, text: text)
    }

    /// The pages in view (brief 4.2.6; Andrei's answer 6 of 21.12: in the open strip and in VoiceOver), in «По
    /// страницам» with the buttons that turn them, which are what a swipe does; their words are the line's where it is of the pages; none
    /// before the pages are drawn.
    private var pages: PolkaStripPages? {
        let pages = score.pages
        guard pages.count > 0 else { return nil }
        // A label's walk and the way back to the cursor stand in the line's place.
        let said = saysPages && score.playheadAway == nil && (links == nil || session.labels.heldWalk == nil)
        return PolkaStripPages(words: said ? nil : session.pagesInView, turns: pageViews.settings.turning == .pages,
                               previous: PolkaAction(title: text["pageView.previous"]) { session.turn(-1) },
                               next: PolkaAction(title: text["pageView.next"]) { session.turn(1) },
                               hasPrevious: pages.first > 1, hasNext: pages.last < pages.count)
    }

    /// «Вернуться к курсору · 6.1» while the cursor is out of sight (kit rules, «Лист на пюпитре» and «Такты числами»;
    /// brief 6.8.4 item 9; canvas C-07), for VoiceOver «Вернуться к курсору, такт 6, доля 1»: the strip's one action.
    /// While it plays, why the page does not follow the cursor is its hint (B-66).
    private var cue: PolkaStripCue? {
        guard let away = score.playheadAway else { return nil }
        let at = player.barBeats.at(away)
        let why = pageViews.settings.turning == .scroll ? "polkaPiece.scrolledAway" : "polkaPiece.turnedAway"
        return PolkaStripCue(title: at.map { text.format("polkaPiece.backToCursor.bar", $0.text) } ?? text["polkaPiece.backToCursor"],
                             spoken: at.map { text.format("polkaPiece.backToCursor.spoken", $0.words(text)) } ?? text["polkaPiece.backToCursor"],
                             hint: session.playing ? text[why] : "", perform: session.returnToPlay)
    }

    // MARK: - The track

    private var track: PolkaPieceTrack {
        PolkaPieceTrack(end: max(session.pieceEnd, 1), units: selection.phrases?.units ?? [], place: selection.selection.map { $0.onset..<$0.end },
                        inView: session.inView, cursor: player.tick, doubts: PolkaStripDoubts(bars: doubts.bars, unread: doubts.unread))
    }

    /// Where the pages start, once they have all told for the layout they have now.
    private var starts: [Double] { score.pages.count == leafing.starts.count ? leafing.starts : [] }

    /// The line is of the pages, thin and open.
    private var byPages: Bool { leafing.by == .pages && !starts.isEmpty }

    private func line(open: Bool) -> some View {
        PolkaPieceStripLine(track: track, open: open, byPages: byPages, starts: starts, shown: score.pages.first...max(score.pages.last, score.pages.first),
                            phrases: selection.phrases, landing: { leafing.landing(on: $0) }, go: go, jump: session.jump)
    }

    /// A page touched on the open line, or a finger led to it on either: the notes show it, the cursor and the place stay.
    private func go(to page: Int) {
        guard !(score.pages.first...score.pages.last).contains(page) else { return }
        session.turn(toPage: page)
        ownPhrases.jumped(to: nil)
        opening.take(.jumped(cursorAway: score.playheadAway != nil))
    }
}
