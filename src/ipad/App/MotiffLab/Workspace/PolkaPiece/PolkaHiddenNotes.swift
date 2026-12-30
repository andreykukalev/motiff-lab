import Combine
import SwiftUI

/// «Спрятать ноты» on the piece screen (2.0 stage 3; brief 4.9.1–4.9.5, 6.8.8; kit rules, «Память (O-04)»; canvas B-09,
/// O-04): what offers the kept layer's closed notes (`ClosedNotes`, the one owner of what is hidden, which hand, the
/// hints drawn and the bars marked «сыграл иначе») to the musician and ends it. Hidden for the chosen place from
/// «Инструменты»; shown for the check by «Показать ноты» and hidden again by «Спрятать ноты», each one action; it
/// ends, and says so, with any other change of the place, with sight-reading and when another view covers the notes
/// (brief 4.9.1); only the shelf's arrow to a neighbouring own phrase takes it along, that phrase's notes hidden at
/// once with the same hands (brief 4.9.5, rule 19). The hints are the ones music-core answers at the place
/// (`understand`'s "tryFirst", by the kept rules of `TryFirst`), taken one at a time in any order, and those taken
/// before stay taken at that place on this iPad (`TryFirstMemory`). Nothing here is counted, judged or kept in the piece
/// but the path memory's step `tryFirst` as the notes are shown after a try (brief 4.9.4).
/// Not here: what is drawn (the page, ClosedNotes.swift), the views (PolkaHiddenHints.swift), the sound.
@MainActor
final class PolkaHiddenNotes: ObservableObject {
    /// The hints of brief 4.9.3 this stage offers, of those the kept ladder knows: the first note of each hand, the
    /// key and its home, the chords, one hand's notes. The simpler version and the notes on the keyboard come with
    /// their own tools; where the line goes and what the place is made of are the musician's to find (rule 16).
    static let offered: Set<TryFirst.Hint> = [.firstNote, .key, .chords, .right, .left]

    let closed: ClosedNotes
    let memory: TryFirstMemory
    /// What music-core understood of the hidden place, for its hints; nil until read and while nothing is hidden.
    @Published private(set) var understanding: Understanding?
    /// The hiding ended by itself a moment ago (another place, sight-reading, another view): the top bar says so
    /// for the kit's notice time (brief 4.9.1: «об этом должно быть сказано»).
    @Published private(set) var endedNow = false
    /// The shelf's arrow is choosing the neighbouring own phrase: the change of the place it makes takes the hiding
    /// along instead of ending it (brief 4.9.5). The session sets it round its call.
    var carries = false
    private let score: ScoreController
    private let text: UIText
    private var following: Set<AnyCancellable> = []
    private var telling: Task<Void, Never>?

    init(score: ScoreController, text: UIText, memory: TryFirstMemory? = nil) {
        self.score = score
        self.text = text
        closed = score.closedNotes
        self.memory = memory ?? TryFirstMemory()
    }

    /// What follows the place, sight-reading and the closed notes themselves. Once, from the session's `wire`.
    func wire(piece: OpenPiece) {
        memory.load(project: TryFirstMemory.project(of: piece))
        // Posted, not awaited: what is hidden reaches the page before the place's band of the same change does.
        closed.changed = { [weak self] in self?.score.postClosed() }
        closed.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &following)
        memory.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &following)
        score.selectionModel.$selection.dropFirst().removeDuplicates()
            .sink { [weak self] place in self?.placeChanged(to: place) }.store(in: &following)
        PageViewModel.shared.$concert.removeDuplicates().filter { $0 }
            .sink { [weak self] _ in self?.end() }.store(in: &following)
    }

    // MARK: - What the screen reads

    /// The notes of the place are hidden now.
    var hidden: Bool { closed.span != nil && !closed.opened }
    /// The notes are shown for the check after a try: «Спрятать ноты» hides the same place.
    var opened: Bool { closed.span != nil && closed.opened }

    /// The top bar's plate while the notes are hidden: «Фраза 3 спрятана» for an own phrase, «Часть 3б спрятана» for a
    /// part, else «Ноты спрятаны»; for the notice time after the hiding ended by itself, «Ноты показаны»; else nil.
    var plate: String? {
        if endedNow { return text["polkaPiece.hidden.ended"] }
        guard hidden else { return nil }
        return Self.plate(of: ownName, text)
    }

    /// The plate's words for a place named `own` (an own phrase's number, with a part's letter), or any other place.
    nonisolated static func plate(of own: String?, _ text: UIText) -> String {
        guard let own else { return text["polkaPiece.hidden.plate"] }
        return text.format(own.contains(where: \.isLetter) ? "polkaPiece.hidden.plate.part" : "polkaPiece.hidden.plate.phrase", own)
    }

    /// The chosen place as the musician's own phrase or part names it: «3», «3б»; nil for any other place.
    var ownName: String? {
        Self.ownName(of: score.selectionModel.selection, in: score.selectionModel.phrases)
    }

    /// The number of the own phrase the place `place` is exactly, with its letter for a part of one; nil otherwise.
    nonisolated static func ownName(of place: ScoreSelection?, in phrases: PiecePhrases?) -> String? {
        phrases?.place(selected: place.map { $0.onset..<$0.end })?.number
    }

    /// Whether a hand can be hidden alone: the place's notes carry both hands.
    var handsOffered: Bool { closed.handsOffered }

    /// The hints offered at the hidden place, from the lightest, as music-core can answer them; none until it has.
    var hints: [TryFirst.Hint] {
        guard hidden, let understanding else { return [] }
        return Self.hints(understanding, hands: closed.hands, apart: closed.handsOffered)
    }

    /// The hints of `offered` music-core answers in `understanding`; a hand's notes only where that hand is hidden
    /// and the hands can be told apart (`TryFirst.hints`, E-self-3).
    nonisolated static func hints(_ understanding: Understanding, hands: PlayerHands, apart: Bool) -> [TryFirst.Hint] {
        let closed: (right: Bool, left: Bool)? = apart ? (hands != .left, hands != .right) : nil
        return TryFirst.hints(understanding, closed: closed).filter(offered.contains)
    }

    /// Whether `hint` was taken at this place, now or on a visit before (kept on this iPad).
    func taken(_ hint: TryFirst.Hint) -> Bool {
        closed.span.map { memory.opened(at: $0).contains(hint) } ?? false
    }

    /// What a taken hint says in words (the key, the chords, the first notes' names), with the app's doubt where it
    /// is not sure (brief 4.9.3); nil for one that only draws.
    func words(_ hint: TryFirst.Hint) -> HintWords? {
        guard taken(hint), let understanding else { return nil }
        return TryFirst.words(hint, understanding).map(HintWords.init)
    }

    /// A hint's words: `shown` on the screen, the doubt's bars in numerals («…ещё нужно проверить: 24., 35–36.»), and
    /// `spoken` by VoiceOver, the bars in words; both music-core's.
    struct HintWords: Equatable {
        let shown: String
        let spoken: String

        init(_ fact: Fact) {
            shown = [fact.text, fact.doubt].compactMap { $0 }.joined(separator: " ")
            spoken = [fact.text, fact.doubtSpoken ?? fact.doubt].compactMap { $0 }.joined(separator: " ")
        }
    }

    // MARK: - What the musician does

    /// «Спрятать ноты»: the notes of the chosen place vanish, both hands, and its hints are read. Nothing with no
    /// place. Changes what the page draws.
    func hide() {
        guard let place = score.selectionModel.selection else { return }
        endedNow = false
        closed.close(place, hands: .both)
        readHints()
    }

    /// Which hand is hidden (brief 4.9.1), the hints taken staying.
    func setHands(_ hands: PlayerHands) {
        closed.setHands(hands)
    }

    /// A hint taken (brief 4.9.3): kept as taken at this place on this iPad, and drawn where it draws: the first
    /// notes on their places, a hand's notes back in the notes. One taken before is drawn only when asked again here.
    func take(_ hint: TryFirst.Hint) {
        guard hidden, let span = closed.span, let understanding else { return }
        memory.open(hint, at: span)
        switch hint {
        case .firstNote:
            let ids = TryFirst.fact(TryFirst.firstNotesFact, understanding)?.places.flatMap(\.noteIds) ?? []
            if !ids.isEmpty { closed.show(.notes(Set(ids))) }
        case .right:
            closed.show(.hand(right: true))
        case .left:
            closed.show(.hand(right: false))
        case .contour, .rhythm, .key, .chords, .pieces, .simpler, .roll:
            break
        }
    }

    /// «Показать ноты» (brief 4.9.4): every note shows for the check, the place kept for hiding it again; the place
    /// counts as tried in the piece's path memory. Changes what the page draws and the piece's path memory.
    func show() {
        guard hidden, let span = closed.span else { return }
        closed.open()
        guard let piece = score.piece, !piece.shownOnly else { return }
        let now = ISO8601DateFormatter().string(from: Date())
        let language = text.language
        Task { _ = await PieceCore(piece: piece.id).keepPathStep(span, door: "tryFirst", now: now, language: language) }
    }

    /// «Спрятать ноты» after a try: the same place with the same hands, the bars marked «сыграл иначе» gone (brief 6.8.8).
    func hideAgain() {
        guard opened, let place = score.selectionModel.selection else { return }
        closed.close(place, hands: closed.hands)
    }

    /// Whether bar `bar` can be marked «сыграл иначе»: it is one of the place's.
    func differsOffered(_ bar: Int) -> Bool {
        score.selectionModel.selection.map { $0.firstBar...max($0.firstBar, $0.lastBar) ~= bar } ?? false
    }

    /// What VoiceOver says of bar `bar`, which lies in `ticks`, after its name (E-closed-15; brief 4.9.4): «Ноты
    /// спрятаны» where notes of it are hidden; while the notes are open after a try, «иначе» on a bar marked so and ""
    /// on one that can be; nil where the hiding has nothing to say of it.
    func spoken(bar: Int, ticks: Range<Double>?) -> String? {
        if hidden, let ticks, closed.hides(ticks) { return text["closed.label"] }
        guard opened, differsOffered(bar) else { return nil }
        return closed.differs.contains(bar) ? text["closed.differs.word"] : ""
    }

    /// «Сыграл иначе» set or taken off a bar of the place open after a try (VoiceOver's action; the page's mark does
    /// the same through `ScoreController.toggleDiffers`).
    func toggleDiffers(_ bar: Int) {
        score.toggleDiffers(bar)
    }

    /// Another view covers the notes, sight-reading began: everything shows and is forgotten, and the top bar says so.
    func end() {
        guard closed.span != nil else { return }
        let wasHidden = hidden
        closed.end()
        understanding = nil
        if wasHidden { tellEnded() }
    }

    // MARK: - What ends it and what takes it along

    /// The place changed. The shelf's arrow to a neighbouring own phrase takes the hiding along (`carries`); any other
    /// change, and the place cleared, ends it (brief 4.9.1). The same place set again changes nothing.
    private func placeChanged(to place: ScoreSelection?) {
        guard let span = closed.span else { return }
        guard let place else { return end() }
        if place.onset..<place.end == span { return }
        guard carries else { return end() }
        carries = false
        closed.move(to: place)
        readHints()
    }

    /// «Как называть ноты» changed: the hints of the place hidden name notes so.
    func renamed() {
        if closed.span != nil { readHints() }
    }

    /// The hints of the place hidden now, read off the main thread; an answer for a place no longer hidden is dropped.
    private func readHints() {
        understanding = nil
        guard let piece = score.piece, let span = closed.span else { return }
        Task { [weak self] in
            let answer = await MusicCore.run { PieceCore(piece: piece.id).send(.understand) }
            guard let self, closed.span == span else { return }
            understanding = Understanding(answer: answer)
        }
    }

    /// «Ноты показаны» in the top bar for the kit's notice time, and to VoiceOver.
    private func tellEnded() {
        UIAccessibility.post(notification: .announcement, argument: text["polkaPiece.hidden.ended"])
        endedNow = true
        telling?.cancel()
        telling = Task { [weak self] in
            try? await Task.sleep(for: .seconds(PolkaMotion.toast))
            guard !Task.isCancelled else { return }
            self?.endedNow = false
        }
    }
}
