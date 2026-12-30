import SwiftUI

/// What the labels ask of the piece screen's session (PolkaPieceSession is it): a notice shown over the notes.
@MainActor
protocol PolkaLabelsHost: AnyObject {
    /// A message on the piece's line, told to VoiceOver.
    func show(_ shown: PolkaSessionNotice)
    /// The notice shown: a label's «Вернуть» goes with its step.
    var told: PolkaTold { get }
}

/// The labels of приёмы on the piece's screen (kit «Полка», «Метки приёмов»; brief 4.11.10, 4.11.11; canvas T-01,
/// T-02, T-04): the piece's labelled places as music-core answered them last, the chosen place's labels put and
/// taken off (the shelf's «Метка»), the signs over the notes and their menu, a label taken off told with its way
/// back, and the walk along a label this piece was opened by with the place after it. The labels are music-core's
/// (`labels`, `labels.edit`), kept in the piece's file; the library's catalogue is told each change. The one owner
/// of its state; the views read it.
@MainActor
final class PolkaPieceLabelsModel: ObservableObject {
    /// The menu of a labelled place's sign: the place, and where its sign is in the notes' view.
    struct Menu: Equatable {
        let place: Range<Double>
        let sign: CGRect
    }

    /// «Следующее место с меткой»: the place, its bars where they are known, and its piece's title when it is
    /// another piece.
    struct Next: Equatable {
        let place: LabelPlaceRef
        var bars: ClosedRange<Int>?
        var otherPiece: String?
    }

    @Published private(set) var places = PieceLabelsAnswer()
    /// The labels as the piece's file keeps them now, by which a change is taken back (`restore`).
    private(set) var kept: [PlaceLabelEntry] = []
    @Published private(set) var walk: PolkaLabelWalk?
    @Published private(set) var next: Next?
    @Published private(set) var menu: Menu?
    /// The library's labels; nil for a piece opened with none (a test, a preview).
    let catalogue: LabelCatalogue?
    /// The session that tells; set once by it.
    weak var host: PolkaLabelsHost?
    /// A walk has chosen its place and waits for it (`arrive`).
    private var arriving = false
    /// The label taken off or moved last: the labels the piece keeps after it and kept before, for «Вернуть».
    private var taken: (state: [PlaceLabelEntry], previous: [PlaceLabelEntry])?
    private let piece: OpenPiece
    private let score: ScoreController
    private let player: Player
    private let text: UIText

    init(piece: OpenPiece, score: ScoreController, player: Player, text: UIText, catalogue: LabelCatalogue?) {
        self.piece = piece
        self.score = score
        self.player = player
        self.text = text
        self.catalogue = catalogue
    }

    /// What follows a touch of a sign on the sheet. Once, from the session's `wire`.
    func wire() {
        score.labelSigns.signTapped = { [weak self] place, sign in self?.signTapped(place, at: sign) }
        score.labelSigns.moved = { [weak self] there in self?.move(there) }
        score.penModel.exchangeLabels = { [weak self] in _ = await self?.edit(facadeRequest(["exchange": $0.fields])) }
    }

    /// The chosen place, in ticks; nil with none.
    var placeTicks: Range<Double>? {
        score.selectionModel.selection.map { $0.onset..<$0.end }
    }

    /// The piece's labelled places read (`labels`) and their signs drawn. As the piece opens.
    func read() async {
        let id = piece.id
        let answer = await MusicCore.run { PieceCore(piece: id).send(.labels) }
        guard let read = PieceLabelsAnswer.read(answer, of: "labels") else { return }
        show(read.labels, kept: read.state)
    }

    /// The labelled places kept and their signs drawn over the notes. Changes `places`, `kept` and the page's signs.
    private func show(_ answer: PieceLabelsAnswer, kept state: [PlaceLabelEntry]) {
        places = answer
        kept = state
        score.labelSigns.show(answer.places.map { place in
            ScoreLabelMark(place: place.ticks, text: PolkaLabelWords.sign(place.names), spoken: spoken(place), sign: place.sign)
        })
    }

    /// What a screen reader says of a labelled place's sign: «Метка: сексты, такты 10–13».
    func spoken(_ place: PieceLabelsAnswer.Place) -> String {
        let named = text.format("polkaPiece.label.sign.spoken", place.names.joined(separator: ", "))
        let at = place.bars.map { player.barBeats.address(of: place.ticks, bars: $0).words(text) }
        return [named, at].compactMap { $0 }.joined(separator: ", ")
    }

    // MARK: - Putting and taking off

    /// A chip of «Метка приёма»: the label put on the chosen place, or taken off it, told with «Вернуть» as from the sign's
    /// menu. Changes the piece's labels and the notice.
    func toggle(_ name: String) {
        guard let place = placeTicks else { return }
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        if places.names(at: place).contains(name) {
            takeOff(name, from: place)
        } else {
            Task { _ = await put(name, on: place) }
        }
    }

    /// The label put on `place`, whatever place is chosen; false when music-core refused it. Changes the piece's labels.
    func put(_ name: String, on place: Range<Double>) async -> Bool {
        await edit(facadeRequest(Self.labelOn(name, place, now: Date()))) != nil
    }

    /// «Снять метку с этого места» of a sign's menu, or its chip: the label taken off, told with «Вернуть». Changes the
    /// piece's labels and the notice.
    func takeOff(_ name: String, from place: Range<Double>) {
        closeMenu()
        let request = facadeRequest(Self.labelOff(name, place))
        Task {
            // A second touch before the first is made changes nothing; one made before this is told has the last word.
            guard let step = await edit(request), step.state != step.previous, step.state == kept else { return }
            taken = step
            host?.show(PolkaSessionNotice(text: text["polkaPiece.label.removed"], offer: .putLabelBack, ofLabels: true))
        }
    }

    /// «Вернуть» after «Метка снята» or «Метка перенесена»: the piece's labels as they were before it, while nothing changed them since
    /// (music-core refuses the step then, and its words say so). Changes the piece's labels and the notice.
    func putBack() {
        host?.told.close(offering: .putLabelBack)
        guard let taken else { return }
        self.taken = nil
        Task { _ = await restore(taken.previous, from: taken.state) }
    }

    /// The piece's labels as they were (`previous`) while they are still `state`; false when music-core refused it, as
    /// something changed them since. Changes the piece's labels.
    func restore(_ previous: [PlaceLabelEntry], from state: [PlaceLabelEntry]) async -> Bool {
        await edit(facadeRequest(["restore": previous.map(\.fields), "expected": state.map(\.fields)])) != nil
    }

    /// `labels.edit` asks: a label put on a place (with when, for the names last used), or taken off it.
    nonisolated static func labelOn(_ name: String, _ place: Range<Double>, now: Date) -> [String: Any] {
        ["add": ["place": placeFields(place), "name": name] as [String: Any], "now": ISO8601DateFormatter().string(from: now)]
    }

    nonisolated static func labelOff(_ name: String, _ place: Range<Double>) -> [String: Any] {
        ["remove": ["place": placeFields(place), "name": name] as [String: Any]]
    }

    nonisolated private static func placeFields(_ place: Range<Double>) -> [String: Any] {
        ["onset": Int(place.lowerBound), "end": Int(place.upperBound)]
    }

    /// One change of the piece's labels made in music-core (`labels.edit`): the signs drawn again and the library's
    /// catalogue told, and the way back of a label taken off before gone; answers what the piece keeps after it and kept
    /// before. A refusal is said in a notice, in music-core's words, and answers nil; a piece opened only to read says it itself
    /// (`PieceEdits.readOnlyTried`).
    private func edit(_ request: String) async -> (state: [PlaceLabelEntry], previous: [PlaceLabelEntry])? {
        let id = piece.id
        let answer = await MusicCore.run { PieceCore(piece: id).send(.labelsEdit, request) }
        guard let read = PieceLabelsAnswer.read(answer, of: "labels.edit") else {
            if !PieceEdits.refusedReadOnly(answer), let refused = facadeObject(answer)?["message"] as? String { host?.show(PolkaSessionNotice(text: refused, ofLabels: true)) }
            return nil
        }
        show(read.labels, kept: read.state)
        if read.state != read.previous {
            taken = nil
            host?.told.close(offering: .putLabelBack)
        }
        if let file = piece.file { await catalogue?.keep(file, labels: read.state, previous: read.previous) }
        if let walk { await readNext(after: walk) }
        return (read.state, read.previous)
    }

    // MARK: - Moving

    /// «Перенести» of a sign's menu: the next tap on the notes is the place's new start. Changes the menu and the signs.
    func askMove(_ place: Range<Double>) {
        closeMenu()
        score.labelSigns.ask(place)
    }

    /// A labelled place led to other bars, or its sign within its own: one step for «назад» on the margin or, on notes where the
    /// stylus does not write and has none, told with «Вернуть». Changes the piece's labels, the pen's history or the notice.
    func move(_ moved: LabelMoved) {
        Task {
            guard let step = await edit(facadeRequest(moved.fields)), step.state != step.previous else { return }
            if score.stylus.opens {
                score.penModel.keep(LabelStep(from: step.previous, to: step.state))
            } else if step.state == kept {
                taken = step
                host?.show(PolkaSessionNotice(text: text["polkaPiece.label.moved"], offer: .putLabelBack, ofLabels: true))
            }
            if case .to(let there) = moved.way, let place = places.place(at: Double(there.lowerBound)..<Double(there.upperBound)) {
                UIAccessibility.post(notification: .announcement, argument: spoken(place))
            }
        }
    }

    // MARK: - The sign's menu

    /// A sign on the sheet touched, or its element by VoiceOver (PolkaPieceLabelElements): its place becomes the
    /// screen's place, as a phrase's number chooses its phrase, and the sign's menu opens beside it; a second touch
    /// of the same sign closes the menu. Changes the place and `menu`.
    func signTapped(_ place: Range<Double>, at sign: CGRect) {
        guard menu?.place != place else { return closeMenu() }
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        menu = Menu(place: place, sign: sign)
        Task { await score.select(place.lowerBound, place.upperBound, replaces: true) }
    }

    /// The sign's menu closed.
    func closeMenu() {
        if menu != nil { menu = nil }
    }

    /// The place changed or the pages moved: a menu of a sign of another place, or of a sign that has moved, goes.
    func menuFollows(pagesMoved: Bool) {
        guard let menu, pagesMoved || menu.place != placeTicks else { return }
        closeMenu()
    }

    // MARK: - Walking a label

    /// The walk along a label, while the screen's place is the walk's place (`PolkaLabelWalk.holds`): then the
    /// piece's line has the walk's ways on (PolkaLabelWalkLine), and the piece keeps neither this place as the one it was left at nor its
    /// phrase to go on from.
    var heldWalk: PolkaLabelWalk? {
        walk.flatMap { $0.holds(placeTicks) ? $0 : nil }
    }

    /// A walk holds the place or is on its way to it: where the piece was left stays as it was.
    var walking: Bool { arriving || heldWalk != nil }

    /// The piece opened from a label, or the walk came to another place of it: the place becomes the screen's as a new
    /// place does (the way back on the shelf, the repeat on, the speed the piece's own) and the notes go there. Changes the place, the
    /// repeat and `walk`.
    func arrive(at walk: PolkaLabelWalk) async {
        self.walk = walk
        next = nil
        let place = walk.place.ticks
        arriving = true
        await score.select(place.lowerBound, place.upperBound, replaces: true)
        arriving = false
        guard heldWalk != nil else { return }
        if !player.cycle { player.apply(.cycle) }
        await score.reveal(place.lowerBound)
        await readNext(after: walk)
    }

    /// «Следующее место с меткой»: in this piece the walk comes to it here; a place of another piece is `open`ed by
    /// the library. Changes the place, or leaves the piece.
    func walkOn(open: (PolkaLabelArrival) -> Void) {
        guard var walk = heldWalk, let next else { return }
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        walk.place = next.place
        if next.otherPiece == nil {
            Task { await arrive(at: walk) }
        } else {
            open(.walk(walk))
        }
    }

    /// The place after the walk's read from the library's catalogue, with its bars and, in another piece, that
    /// piece's title; none after the last place. Changes `next`.
    private func readNext(after walk: PolkaLabelWalk) async {
        guard let catalogue else { return }
        var shown: PolkaPieceLabelsModel.Next?
        if let next = await catalogue.next(of: walk.label, order: walk.order, after: walk.place) {
            if !next.otherPiece {
                shown = .init(place: next.place, bars: places.place(at: next.place.ticks)?.bars)
            } else if let file = catalogue.file(of: next.project) {
                let title = catalogue.library.entries.first { $0.url == file }?.title ?? ProjectFiles.title(of: file.lastPathComponent)
                let bars = await LabelCatalogue.places(in: file)?.place(at: next.place.ticks)?.bars
                shown = .init(place: next.place, bars: bars, otherPiece: title)
            }
        }
        guard self.walk == walk else { return }
        if self.next != shown { self.next = shown }
    }
}
