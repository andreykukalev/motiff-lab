import Foundation

/// The one door to open next (v1.15 «Путь фразы», the doors lane's part 4): once the selection has sounded whole at
/// least once, the first of its doors not yet opened for it is filled (`DSItemStyle.filled`, no colour of its own). The
/// path memory (v1.16, decision record 0040): a place the player worked at starts from the doors passed there before,
/// on any day and either iPad, and each door opened, or the place heard whole, is kept with the piece through music-core
/// (`path.step`, saved by the piece's `project.save`); the places are music-core's (`memory`). The one owner of that
/// state (CLAUDE.md rule 3), the workspace's: `load` as the screen appears, `start` from `selectionChanged`, `hear` from
/// `playerMoved`, `open` from the doors (`SelectionActions`) and, for «Сам» (v1.18), from «Открыть ноты» alone: a try
/// without the check is no step (plan default 4).
@MainActor
final class DoorPath: ObservableObject {
    /// Whether the selection has sounded whole since it was made, or was heard whole at its place before.
    @Published private(set) var heard = false
    /// The doors opened for it: run, or an item of their menu chosen; at a place worked before, those passed there too.
    @Published private(set) var opened: Set<SelectionActions.Action> = []
    /// The places music-core keeps for the piece, named in the interface's language; nil before they are read and where
    /// nothing is kept (`load`).
    @Published private(set) var memory: PathAnswer?
    /// Told when the places change, so the phrases' numbers show their dots again (`ScoreController.workedPlaces`).
    var placesAdded: (@MainActor () -> Void)?
    private var hearing: WholeHearing?
    /// The piece the path is read from; nil on a view only shown over the piece, which has none (E-path-4, E-path-6).
    private var core: PieceCore?
    /// Whether steps are kept: not in a project a later version saved, open read-only and never saved (E-path-9).
    private var keeping = false

    /// The selection's doors that music-core keeps, in its order; the piece's doors are not kept.
    static let keptDoors: [SelectionActions.Action] = [.tryFirst, .howToPlay, .understand, .own, .next]

    /// The door filled among `doors`: the first not opened, once the selection was heard whole or its notes were opened
    /// after «Сам»; nil before. «Сам» is filled only where the piece was `tried` (plan default 2): before, the advice
    /// starts with «Как сыграть» as in 1.16.
    static func emphasised(_ doors: [SelectionActions.Action], heard: Bool, opened: Set<SelectionActions.Action>, tried: Bool) -> SelectionActions.Action? {
        guard heard || opened.contains(.tryFirst) else { return nil }
        return doors.first { !opened.contains($0) && (tried || $0 != .tryFirst) }
    }

    /// Whether «Сам» was passed at some place of the piece: for this selection now (before music-core keeps it, or where
    /// nothing is kept), or as music-core's `path` answers it (`tried`, the rule its next door follows).
    var tried: Bool {
        opened.contains(.tryFirst) || memory?.tried == true
    }

    /// The «Продолжить» card's line of the place passed last (v1.16): «Середина раздела A: пробовали сами. Дальше — как
    /// сыграть», in `text`'s language, the place as music-core names it, the last door as what was done there
    /// (`path.done.*`), the next as the door (`path.door.*`); empty where none is kept.
    static func cardLine(_ memory: PathAnswer?, _ text: UIText) -> String {
        guard let place = memory?.latestPlace else { return "" }
        let last = text["path.done.\(place.last)"]
        guard let next = place.next else { return text.format("path.lineDone", place.name, last) }
        return text.format("path.line", place.name, last, text["path.door.\(next)"])
    }

    /// The piece's places read from music-core, and kept with it from now on unless `keeping` is false (a project open
    /// read-only); `core` nil, nothing is read or kept (a view only shown over the piece). Changes `memory`.
    func load(_ core: PieceCore?, keeping: Bool) async {
        self.core = core
        self.keeping = keeping
        memory = await core?.path(language: UIText.current.language).value
    }

    /// A new selection, or none: at a place worked before, the doors passed there and whether it was heard whole; else
    /// nothing heard and no door opened yet. Changes `heard` and `opened`.
    func start(_ selection: ScoreSelection?) {
        let span = selection.map { $0.onset..<$0.end }
        guard span != hearing?.span else { return }
        hearing = span.map(WholeHearing.init)
        let place = span.flatMap { span in memory?.places.first { $0.span == span } }
        let wasHeard = place?.doors.contains("listen") ?? false
        let passed = Set(Self.keptDoors.filter { place?.doors.contains(Self.name($0)) ?? false })
        if heard != wasHeard { heard = wasHeard }
        if opened != passed { opened = passed }
    }

    /// Where the music is now: the selection heard whole once it has been, and kept so with the piece. Changes `heard` and
    /// the project.
    func hear(_ tick: Double, playing: Bool) {
        guard var hearing, !hearing.heard else { return }
        hearing.hear(tick, playing: playing)
        self.hearing = hearing
        guard hearing.heard else { return }
        if !heard { heard = true }
        keepStep("listen", at: hearing.span)
    }

    /// A door opened for the selection, kept with the piece where it is one of the selection's; a lit door pressed only to
    /// close its panel is not opened and is not told here (`SelectionActions.run`). Changes `opened` and the project.
    func open(_ door: SelectionActions.Action) {
        if !opened.contains(door) { opened.insert(door) }
        if let span = hearing?.span, Self.keptDoors.contains(door) { keepStep(Self.name(door), at: span) }
    }

    /// The door's name in the project file and the facade ("howToPlay"), as Swift names the case.
    private static func name(_ door: SelectionActions.Action) -> String {
        String(describing: door)
    }

    /// `door` passed at `span` now (the device's time), kept through music-core (`path.step`); the places as it answers
    /// them then, the phrases' dots told when the places changed (one new, or the oldest dropped for it). Changes `memory`
    /// and the project, which the piece's save writes.
    private func keepStep(_ door: String, at span: Range<Double>) {
        guard let core, keeping else { return }
        let now = SourcesController.now()
        Task {
            guard let answer = await core.keepPathStep(span, door: door, now: now, language: UIText.current.language).value else { return }
            let added = answer.places.map(\.span) != memory?.places.map(\.span)
            memory = answer
            if added { placesAdded?() }
        }
    }
}

/// Whether a span has sounded whole (pure, `DoorPathTests`): the playing began within `slack` of its start and reached
/// within `slack` of its end, or came round from there to its start, as Цикл loops it. A seek or a stop on the way starts
/// over.
struct WholeHearing: Equatable {
    /// A sixteenth at 480 ticks a quarter: the music polled 30 times a second still lands inside it below 450 bpm.
    static let slack = 120.0
    let span: Range<Double>
    private(set) var heard = false
    private var began = false
    private var last: Double?

    init(_ span: Range<Double>) {
        self.span = span
    }

    mutating func hear(_ tick: Double, playing: Bool) {
        defer { last = playing ? tick : nil }
        guard !heard else { return }
        guard playing else {
            began = false
            return
        }
        let nearEnd = span.upperBound - Self.slack
        let cameRound = last.map { $0 >= nearEnd - Self.slack && tick < $0 } ?? false
        if began, tick >= nearEnd || cameRound {
            heard = true
            return
        }
        // Outside the span, or moved back within it by hand: listening starts over.
        if !span.contains(tick) || (last.map { tick < $0 } ?? false) { began = false }
        if span.contains(tick), tick < span.lowerBound + Self.slack { began = true }
    }
}
