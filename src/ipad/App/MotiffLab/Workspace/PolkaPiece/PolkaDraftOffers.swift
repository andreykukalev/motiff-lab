import Foundation

/// What is shown on the open draft's sheet before it is put there (canvas B-50, DR-14; brief 4.10.25, 4.14.7): an accompaniment by a pattern, or the
/// assistant's proposal. One at a time, in the place of the tries, heard as a try is; nothing of it is kept until the musician puts it (`PolkaDraftTries.put`).
/// The one owner of what the place can be accompanied by, of which offer is shown and of the bar whose chord is asked.
@MainActor
final class PolkaDraftOffers: ObservableObject {
    /// The patterns, and the kinds of chord a bar can have; nil before they are read.
    @Published private(set) var patterns: DraftAccompanimentsAnswer?
    /// Shown, or on its way to the sheet.
    @Published private(set) var shown: DraftOffer?
    /// The chord touched over a bar of a try.
    @Published var chord: DraftEvent.Chord?
    weak var draft: PolkaDraft?

    private let piece: Int32
    private let tries: PolkaDraftTries
    /// The place `patterns` are of.
    private var of: String?
    /// The row chosen before the first offer.
    private var before: String?
    /// The try among them the assistant can change (`PolkaDraft.built`).
    private var built: String?

    init(piece: Int32, tries: PolkaDraftTries) {
        self.piece = piece
        self.tries = tries
        tries.changed = { [weak self] in self?.rest() }
    }

    /// The sheet goes.
    func end() {
        (draft, patterns, chord, of) = (nil, nil, nil, nil)
        rest()
    }

    /// Reads what the draft's place can be accompanied by, unless it is known.
    func read() async {
        guard let draft, let place = draft.place, place != of else { return }
        let answer = await PieceCore(piece: piece).draftAccompaniments(draft.id, place: place).value
        guard self.draft === draft, draft.place == place else { return }
        (of, patterns) = (answer == nil ? nil : place, answer)
    }

    // MARK: - One shown

    /// The pattern shown; nil while none is.
    var style: DraftAccompanimentsAnswer.Style? {
        guard let shown, let draft, let written = draft.from?.written else { return nil }
        return patterns?.styles.first { .accompaniment($0.style, of: written) == shown }
    }

    func show(_ style: DraftAccompanimentsAnswer.Style) {
        if let written = draft?.from?.written { show(.accompaniment(style.style, of: written)) }
    }

    func show(_ offer: DraftOffer) {
        guard let draft, offer != shown else { return }
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        take(offer, over: draft)
        Task { await draft.read(offer: offer) }
    }

    /// The offer heard or stopped, shown first where it is not.
    func hear(_ offer: DraftOffer) {
        guard let draft else { return }
        guard offer != draft.offer else {
            // Its button says «Пауза» through both turns of a pair it is compared in.
            return draft.sound.playing && draft.row?.offered == true ? draft.sound.pause() : draft.play(DraftOffer.row)
        }
        take(offer, over: draft)
        Task { await draft.read(sounds: true, offer: offer) }
    }

    private func take(_ offer: DraftOffer, over draft: PolkaDraft) {
        if shown == nil { (before, built) = (draft.chosen, draft.built) }
        shown = offer
    }

    /// The try the assistant's next question is about: the one chosen, or chosen before the offer shown; nil on what is written.
    var asked: String? { shown == nil ? draft?.built : built }

    /// Nothing is offered any more: the tries are back, the one chosen before among them. What is written or the recording's notes, on the sheet
    /// all along, do not come back into a pair being compared: that would end the comparison, which goes on with the last try.
    func clear() {
        guard let draft, shown != nil else { return }
        let back = draft.choice.comparing && draft.rows.contains { $0.variant == before } ? nil : before
        rest()
        Task { await draft.read(choosing: back) }
    }

    /// The sheet is read without the offer next: closed, put, or another change of the draft is made (`PolkaDraftTries.changed`).
    private func rest() { (shown, before, built) = (nil, nil, nil) }

    /// The offer becomes a try (`PolkaDraftTries.put`); refused, it leaves the sheet, where the tries are back.
    func put(_ offer: DraftOffer, words: String? = nil, kept: ((Bool) -> Void)? = nil) {
        let back = before
        rest()
        tries.put(offer, words: words, kept: kept) { [weak self] in
            guard let self, shown == nil, let draft else { return }
            Task { await draft.read(choosing: back) }
        }
    }

    // MARK: - A bar's chord

    /// The chord touched, as it stands now, and the number of its bar in the piece; nil once the try or the bar went.
    var touched: (chord: DraftLanesAnswer.Accompaniment.Chord, bar: Int)? {
        guard let chord, let row = draft?.rows.first(where: { $0.variant == chord.variant }), let chords = row.accompaniment?.chords,
              chords.indices.contains(chord.bar), row.bars.indices.contains(chord.bar) else { return nil }
        return (chords[chord.bar], row.bars[chord.bar].number)
    }

    /// The bar's chord in this try alone; nil: the bar is silent.
    func set(_ root: (step: Int, alter: Int)?, quality: String) {
        guard let chord else { return }
        self.chord = nil
        draft?.choose(chord.variant)
        tries.chord(chord.variant, bar: chord.bar, root.map { ["step": $0.step, "alter": $0.alter, "quality": quality] } ?? [:])
    }
}
