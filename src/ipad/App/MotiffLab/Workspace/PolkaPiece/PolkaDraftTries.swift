import Foundation

/// What is done with the tries of the open draft (canvas B-30, B-32, B-33, B-46; brief 4.10.6): a try changed, made from a row, named, put back to what
/// is written, taken away with a way back. music-core makes the notes (`drafts.try`); each change shows on the sheet and sounds at
/// once, one after another however fast they are asked for. The one owner of what the panel «Изменить пробу» offers for the row chosen, of the try whose
/// «•••» is open and of the one whose name is asked.
@MainActor
final class PolkaDraftTries: ObservableObject {
    /// What can be done with the row chosen; nil before it is read. Read only while the panel is open.
    @Published private(set) var offers: DraftTryOffersAnswer?
    @Published var menu: DraftEvent.More?
    @Published var naming: PolkaDraftRow?
    weak var draft: PolkaDraft?

    private let piece: OpenPiece
    private let sources: SourcesController
    private let told: PolkaTold
    private let text: UIText
    private let steps = InkQueue()
    /// The row `offers` are of, as it was when they were read.
    private var of: PolkaDraftRow?
    /// How many changes are on their way, and the row the last of them made another of: what was asked of that row meanwhile is meant for the new one.
    private var coming = (changes: 0, from: "", to: "")
    /// The notice whose «Вернуть» puts a try back, and the try.
    private var removed: (notice: UUID, variant: String)?

    init(piece: OpenPiece, sources: SourcesController, told: PolkaTold, text: UIText) {
        self.piece = piece
        self.sources = sources
        self.told = told
        self.text = text
    }

    /// The sheet goes.
    func end() {
        (draft, offers, of, menu, naming, removed) = (nil, nil, nil, nil, nil, nil)
    }

    /// Reads what can be done with the row chosen, unless it is known.
    func read() async {
        guard let draft, let row = draft.row, row != of, let answer = await offered(of: row.variant) else { return }
        guard self.draft?.row == row else { return }
        (of, offers) = (row, answer)
    }

    private func offered(of variant: String) async -> DraftTryOffersAnswer? {
        guard let draft, let place = draft.place else { return nil }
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
        guard let on = offers?.offers?.rhythmOnly.on, let row = draft?.row else { return }
        change(["rhythmOnly": !on], copy: !on && row.changed)
    }

    /// One step further than the try stands by then, so quick presses add up.
    private func move(_ field: String, up: Bool, _ moved: @escaping (DraftTryOffersAnswer.Offers) -> DraftTryOffersAnswer.Moved) {
        ask { [weak self] variant in
            guard let self, let now = await offered(of: variant)?.offers.map(moved), up ? now.up : now.down else { return }
            await make([field: now.by + (up ? 1 : -1)], of: variant)
        }
    }

    private func change(_ fields: [String: Any], copy: Bool = false) {
        ask { [weak self] in await self?.make(copy ? fields.merging(["copy": true]) { $1 } : fields, of: $0) }
    }

    // MARK: - A row's own

    /// «Новая проба»: a copy of any row, chosen.
    func copy(_ variant: String) { ask(variant) { [weak self] in await self?.make(["copy": true], of: $0) } }

    func back(_ variant: String) { ask(variant) { [weak self] in await self?.make(["written": true], of: $0) } }

    /// An empty name takes the musician's own away: «Проба 2» again.
    func name(_ variant: String, _ name: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        ask(variant) { [weak self] in await self?.make(["name": name.isEmpty ? NSNull() : name], of: $0) }
    }

    /// The try taken away, with a way back on the sheet's line.
    func remove(_ row: PolkaDraftRow) {
        ask(row.variant) { [weak self] variant in
            guard let self, let draft, await send(.draftsRemoveTry, ["variant": variant]) != nil else { return }
            await draft.read()
            guard self.draft === draft else { return }
            let notice = PolkaSessionNotice(text: text.format("polkaDraft.try.removed", row.title), bringsBack: true)
            removed = (notice.id, variant)
            told.show(notice)
        }
    }

    /// «Вернуть» of a try taken away; false for a notice of anything else.
    func putBack(_ notice: PolkaSessionNotice) -> Bool {
        guard let gone = removed, gone.notice == notice.id else { return false }
        keepRemoved()
        ask(gone.variant) { [weak self] variant in
            guard let self, let draft, await send(.draftsUndo, [:]) != nil else { return }
            await draft.read(choosing: variant)
        }
        return true
    }

    /// Something else of the draft changes: a way back would take that back instead, so it goes.
    func keepRemoved() {
        if let removed, told.notice?.id == removed.notice { told.close() }
        removed = nil
    }

    // MARK: - One after another

    /// `step` with the row `variant`, the one chosen when none, once those before it are done.
    private func ask(_ variant: String? = nil, _ step: @escaping @MainActor (String) async -> Void) {
        guard piece.triesChange(), let asked = variant ?? draft?.chosen else { return }
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        coming.changes += 1
        steps.then { [weak self] in
            guard let self else { return }
            if draft != nil { await step(coming.from == asked ? coming.to : asked) }
            coming.changes -= 1
            if coming.changes == 0 { (coming.from, coming.to) = ("", "") }
        }
    }

    /// The change made by music-core and shown; the try it made instead of the row is chosen.
    private func make(_ fields: [String: Any], of variant: String) async {
        guard let draft, let answer = await send(.draftsTry, fields.merging(["variant": variant, "now": SourcesController.now()]) { $1 }) else { return }
        let made = answer["variant"] as? String ?? variant
        if made != variant { (coming.from, coming.to) = (variant, made) }
        await draft.read(choosing: made == variant ? nil : made)
    }

    /// A change of the draft's place, saved in the piece's file at once; nil, said on the sheet's line, when music-core refused it.
    private func send(_ call: PieceCore.Call, _ fields: [String: Any]) async -> [String: Any]? {
        guard let draft, let place = draft.place else { return nil }
        let answer = await sources.change(call, fields.merging(["draft": draft.id, "place": place]) { $1 })
        if answer == nil { say(sources.status) } else { told.close() }
        return answer
    }

    private func say(_ why: String?) {
        told.show(PolkaSessionNotice(text: why ?? text["polkaDraft.unread"]))
    }
}
