import Foundation

/// What is done with the tries of the open draft (canvas B-30, B-32, B-33, B-46; brief 4.10.6): a try changed, made from a row, named, put back to what
/// is written, taken away with a way back, put into the piece and out of it (B-38, B-39; 4.10.24). music-core makes the notes (`drafts.try`); each change shows on the sheet and sounds at
/// once, one after another however fast they are asked for. The one owner of what the panel «Изменить пробу» offers for the row chosen, of the try whose
/// «•••» is open and of the one whose name is asked.
@MainActor
final class PolkaDraftTries: ObservableObject {
    /// What can be done with the row chosen; nil before it is read. Read only while the panel is open.
    @Published private(set) var offers: DraftTryOffersAnswer?
    @Published var menu: DraftEvent.More?
    @Published var naming: PolkaDraftRow?
    weak var draft: PolkaDraft?
    /// The draft was changed and its sheet is about to be read again, without what was only offered on it.
    var changed: (() -> Void)?

    private let piece: OpenPiece
    private let sources: SourcesController
    private let standing: PolkaStandingTries
    private let told: PolkaTold
    private let text: UIText
    private let steps = InkQueue()
    /// The row `offers` are of, as it was when they were read.
    private var of: PolkaDraftRow?
    /// How many changes are on their way, and the row the last of them made another of: what was asked of the row chosen meanwhile is meant for the new one.
    private var coming = (changes: 0, from: "", to: "")
    /// The try whose last change the notice's button takes back: taken away, or gone from the piece by it.
    private var undone: String?
    /// The offer put last, while «Отменить» can take it out again: hears whether the draft has it.
    private var kept: ((Bool) -> Void)?

    init(piece: OpenPiece, sources: SourcesController, standing: PolkaStandingTries, told: PolkaTold, text: UIText) {
        self.piece = piece
        self.sources = sources
        self.standing = standing
        self.told = told
        self.text = text
    }

    /// The sheet goes.
    func end() {
        (draft, offers, of, menu, naming, undone, kept) = (nil, nil, nil, nil, nil, nil, nil)
    }

    /// Reads what can be done with the row chosen, unless it is known.
    func read() async {
        guard let draft, let row = draft.row, row != of else { return }
        guard row.kept else { return (of, offers) = (nil, nil) }
        let answer = await offered(of: row.variant, draft)
        guard self.draft === draft, draft.row == row else { return }
        // Not read, nothing is offered: what the row before had is not this one's.
        (of, offers) = (answer == nil ? nil : row, answer)
    }

    private func offered(of variant: String, _ draft: PolkaDraft) async -> DraftTryOffersAnswer? {
        guard let place = draft.place else { return nil }
        let answer = await PieceCore(piece: sources.piece).draftTryOffers(draft.id, place: place, variant: variant)
        if answer.value == nil { say(answer.message) }
        return answer.value
    }

    // MARK: - The row chosen changed

    func pattern(_ change: String) { self.change(["pattern": change]) }

    /// A rhythm; `meter`, which one «Другой размер» is.
    func rhythm(_ change: String, meter: [Int]? = nil) {
        self.change(["rhythm": change].merging(meter.map { ["meter": $0] } ?? [:]) { $1 })
    }

    func ornaments(_ on: Bool) { change(["ornaments": on]) }

    /// One octave up or down, or one semitone.
    func octave(up: Bool) { move("octave", up: up) { $0.octave } }
    func semitone(up: Bool) { move("semitones", up: up) { $0.semitones } }

    /// Each hand on one pitch: a new try from one already changed, so its melody stays to compare with; pressed again, the pitches are back.
    func rhythmOnly() {
        ask { [weak self] draft, variant in
            guard let self, let on = await offered(of: variant, draft)?.offers?.rhythmOnly.on else { return }
            let changed = draft.rows.first { $0.variant == variant }?.changed == true
            await make(["rhythmOnly": !on, "copy": !on && changed], of: variant, draft, sounds: true)
        }
    }

    /// One step further than the try stands by then, so quick presses add up.
    private func move(_ field: String, up: Bool, _ moved: @escaping (DraftTryOffersAnswer.Offers) -> DraftTryOffersAnswer.Moved) {
        ask { [weak self] draft, variant in
            guard let self, let now = await offered(of: variant, draft)?.offers.map(moved), up ? now.up : now.down else { return }
            await make([field: now.by + (up ? 1 : -1)], of: variant, draft, sounds: true)
        }
    }

    /// The chord of a `bar` of an accompaniment, the bars from 0, by what `drafts.try` takes of one; the bar is silent with nothing of it given.
    func chord(_ variant: String, bar: Int, _ chord: [String: Any]) {
        ask(variant) { [weak self] in await self?.make(["chords": [chord.merging(["bar": bar]) { $1 }]], of: $1, $0, sounds: true) }
    }

    private func change(_ fields: [String: Any]) {
        ask { [weak self] in await self?.make(fields, of: $1, $0, sounds: true) }
    }

    /// A note of the row chosen changed by hand (`drafts.tryNote`; canvas B-31). `done` hears what music-core answered, before the sheet has it; nil: it is refused.
    func note(_ fields: [String: Any], done: @escaping @MainActor ([String: Any]?) -> Void) {
        let asks = ask { [weak self] draft, variant in await self?.make(fields, of: variant, draft, by: .draftsTryNote, done: done) }
        if !asks { done(nil) }
    }

    // MARK: - A row's own

    /// «Новая проба»: a copy of any row, chosen.
    func copy(_ variant: String) { ask(variant) { [weak self] in await self?.make(["copy": true], of: $1, $0) } }

    func back(_ variant: String) { ask(variant) { [weak self] in await self?.make(["written": true], of: $1, $0) } }

    /// An empty name takes the musician's own away: «Проба 2» again.
    func name(_ variant: String, _ name: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        ask(variant) { [weak self] in await self?.make(["name": name.isEmpty ? NSNull() : name], of: $1, $0) }
    }

    /// The try taken away, with a way back on the sheet's line.
    func remove(_ row: PolkaDraftRow) {
        ask(row.variant) { [weak self] draft, variant in
            guard let self, let answer = await send(.draftsRemoveTry, ["variant": variant], draft) else { return }
            await draft.read()
            let detail = Self.returned(answer) ? text["polkaTry.written"] : nil
            tell(PolkaSessionNotice(text: text.format("polkaDraft.try.removed", row.title), detail: detail, offer: .putTryBack), of: variant, draft)
        }
    }

    /// What a change did to the try `variant`, said on the sheet's line with its way back. With another change already asked for there is none: it would take that one back.
    private func tell(_ notice: PolkaSessionNotice, of variant: String, _ draft: PolkaDraft) {
        guard self.draft === draft else { return }
        var notice = notice
        if coming.changes == 1 { undone = variant } else { notice.offer = nil }
        told.show(notice)
    }

    /// Whether what is written came back to the piece with a change of a draft.
    private static func returned(_ answer: [String: Any]) -> Bool { answer["returned"] as? Bool == true }

    /// «Вернуть» or «Отменить» of the last change told of (`tell`).
    func putBack() {
        guard let gone = undone else { return }
        ask(gone) { [weak self] draft, variant in
            guard let self, await send(.draftsUndo, [:], draft) != nil else { return }
            await draft.read(choosing: variant)
        }
    }

    /// Something else of the draft changes: a way back would take that back instead, so it goes.
    func keepRemoved() {
        for offer in [PolkaSessionNotice.Offer.putTryBack, .undoTry, .takeOfferOut] { told.close(offering: offer) }
        (undone, kept) = (nil, nil)
    }

    // MARK: - An offer, the recording beside

    /// An offer made a try of the draft, chosen. With `words` the sheet's line says them, and «Отменить» there takes the try out again;
    /// `kept` hears each time whether the draft has it, `refused` that it could not be put.
    func put(_ offer: DraftOffer, words: String? = nil, kept: ((Bool) -> Void)? = nil, refused: @escaping () -> Void) {
        let asked = ask { [weak self] draft, variant in
            guard let self else { return }
            guard await make(offer.foundation, of: variant, draft) else { return refused() }
            kept?(true)
            guard let words, self.draft === draft else { return }
            // With another change already asked for, the way back would take that one back.
            let alone = coming.changes == 1
            if alone { self.kept = kept }
            told.show(PolkaSessionNotice(text: words, offer: alone ? .takeOfferOut : nil))
        }
        if !asked { refused() }
    }

    /// «Отменить» of the offer put last.
    func takeOfferOut() {
        guard let kept else { return }
        ask { [weak self] draft, _ in
            guard let self, await send(.draftsUndo, [:], draft) != nil else { return }
            kept(false)
            await draft.read()
        }
    }

    /// What of the piece's recording stands beside the draft, in the fields of `drafts.beside`; `offered`: what the sheet offers by then, which stays.
    func beside(_ fields: [String: Any], offered: @escaping () -> DraftOffer?) {
        ask { [weak self] draft, _ in
            guard let self, await send(.draftsBeside, fields.merging(["now": SourcesController.now()]) { $1 }, draft) != nil else { return }
            await draft.read(offer: offered())
        }
    }

    // MARK: - In the piece

    /// «Поставить»: the try stands in the piece in the place of what is written, or of another try there, and nothing is asked.
    func putIn(_ variant: String) {
        ask(variant) { [weak self] draft, variant in
            guard let self, let answer = await send(.draftsPutIn, ["variant": variant, "now": SourcesController.now()], draft) else { return }
            await show(answer, of: variant, draft)
            guard self.draft === draft else { return }
            told.show(PolkaSessionNotice(text: text["polkaTry.put"], offer: .openInNotes))
        }
    }

    /// The arrow back: what is written is in the piece again, the try stays here.
    func takeOut(_ variant: String) {
        ask(variant) { [weak self] draft, _ in
            guard let self, await send(.draftsTakeOut, [:], draft) != nil else { return }
            standing.sayWritten()
            await draft.read()
        }
    }

    // MARK: - One after another

    /// `step` with the row `variant`, the one chosen when none, once those before it are done. The way back of a try taken away goes at once:
    /// behind another change it would take that back. False when nothing can be changed now.
    @discardableResult
    private func ask(_ variant: String? = nil, _ step: @escaping @MainActor (PolkaDraft, String) async -> Void) -> Bool {
        guard piece.triesChange(), let draft, let asked = variant ?? draft.chosen else { return false }
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        keepRemoved()
        coming.changes += 1
        steps.then { [weak self, weak draft] in
            guard let self else { return }
            // Of a sheet closed meanwhile nothing is changed any more.
            if let draft, self.draft === draft { await step(draft, variant == nil && coming.from == asked ? coming.to : asked) }
            coming.changes -= 1
            if coming.changes == 0 { (coming.from, coming.to) = ("", "") }
        }
        return true
    }

    /// The change made by music-core and shown; a try that stood in the piece and has no place there any more leaves it, said with the way back. `sounds`: it is heard at once. `done` hears the answer first. False when it was refused.
    @discardableResult
    private func make(_ fields: [String: Any], of variant: String, _ draft: PolkaDraft, sounds: Bool = false, by call: PieceCore.Call = .draftsTry,
                      done: (@MainActor ([String: Any]?) -> Void)? = nil) async -> Bool {
        let answer = await send(call, ["variant": variant, "now": SourcesController.now()].merging(fields) { $1 }, draft)
        done?(answer)
        guard let answer else { return false }
        await show(answer, of: variant, draft, sounds: sounds)
        if Self.returned(answer) { tell(PolkaSessionNotice(text: text["polkaTry.returned"], offer: .undoTry), of: variant, draft) }
        return true
    }

    /// The draft as the change left it; the try it made instead of the row is chosen.
    private func show(_ answer: [String: Any], of variant: String, _ draft: PolkaDraft, sounds: Bool = false) async {
        let made = answer["variant"] as? String ?? variant
        if made != variant { (coming.from, coming.to) = (variant, made) }
        await draft.read(choosing: made == variant ? nil : made, sounds: sounds)
    }

    /// A change of the draft's place, saved in the piece's file at once, the piece's notes following where a try stands in them; nil, said on the sheet's line, when music-core refused it.
    private func send(_ call: PieceCore.Call, _ fields: [String: Any], _ draft: PolkaDraft) async -> [String: Any]? {
        guard let place = draft.place else { return nil }
        let answer = await sources.change(call, fields.merging(["draft": draft.id, "place": place]) { $1 })
        guard let answer else {
            say(sources.status)
            return nil
        }
        told.close()
        await standing.read()
        // The recording beside leaves the offer on the sheet (`beside`).
        if call != .draftsBeside { changed?() }
        return answer
    }

    private func say(_ why: String?) {
        told.show(PolkaSessionNotice(text: why ?? text["polkaDraft.unread"]))
    }
}
