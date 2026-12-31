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

    init(piece: Int32, tries: PolkaDraftTries) {
        self.piece = piece
        self.tries = tries
    }

    /// The sheet goes.
    func end() {
        (draft, patterns, shown, chord, of, before) = (nil, nil, nil, nil, nil, nil)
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
        if shown == nil { before = draft.chosen }
        shown = offer
        Task { await draft.read(offer: offer) }
    }

    /// The offer heard or stopped, shown first where it is not.
    func hear(_ offer: DraftOffer) {
        guard let draft else { return }
        guard offer != draft.offer else { return draft.play(DraftOffer.row) }
        shown = offer
        Task { await draft.read(sounds: true, offer: offer) }
    }

    /// Nothing is offered any more: the tries are back, the one chosen before among them.
    func clear() {
        guard let draft, shown != nil else { return }
        let back = before
        (shown, before) = (nil, nil)
        Task { await draft.read(choosing: back) }
    }

    /// The offer becomes a try (`PolkaDraftTries.put`).
    func put(_ offer: DraftOffer, words: String? = nil, kept: ((Bool) -> Void)? = nil) {
        (shown, before) = (nil, nil)
        tries.put(offer, words: words, kept: kept)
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
