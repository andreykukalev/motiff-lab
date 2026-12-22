import SwiftUI

/// The labels of приёмы as the piece's screen holds them (kit «Полка», «Метки приёмов»; brief 4.11.10, 4.11.11):
/// the piece's labelled places as music-core answered them last, the walk along a label this piece was opened by
/// with the place after it, and the sign's menu while it is open. Written by the session alone
/// (PolkaPieceSession's labels, below); the views read it.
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

    @Published fileprivate(set) var places = PieceLabelsAnswer()
    @Published fileprivate(set) var walk: PolkaLabelWalk?
    @Published fileprivate(set) var next: Next?
    @Published fileprivate(set) var menu: Menu?
    /// The library's labels; nil for a piece opened with none (a test, a preview).
    let catalogue: LabelCatalogue?
    /// Where the cursor stood before the walk came to its place, for «Вернуть прежнее» of the open strip.
    fileprivate var cursorBefore: Double?
    /// The label taken off last with «Снять метку»: the labels the piece keeps after it and kept before, for «Вернуть».
    fileprivate var taken: (state: [PlaceLabelEntry], previous: [PlaceLabelEntry])?

    init(catalogue: LabelCatalogue?) {
        self.catalogue = catalogue
    }
}

/// The labels of приёмы on the piece's screen (kit «Полка», «Метки приёмов»; brief 4.11.10, 4.11.11; canvas T-01,
/// T-02, T-04): the chosen place's labels put and taken off (the shelf's «Метка»), the signs over the notes and
/// their menu, a label taken off told with its way back, and the walk along a label's places. The labels are
/// music-core's (`labels`, `labels.edit`), kept in the piece's file; the library's catalogue is told each change.
extension PolkaPieceSession {
    /// What follows a touch of a sign on the sheet. Once, from `wire`.
    func wireLabels() {
        score.labelTapped = { [weak self] place, sign in self?.labelTapped(place, at: sign) }
    }

    /// The chosen place, in ticks; nil with none.
    var placeTicks: Range<Double>? {
        score.selectionModel.selection.map { $0.onset..<$0.end }
    }

    /// The piece's labelled places read (`labels`) and their signs drawn. As the piece opens.
    func readLabels() async {
        let id = piece.id
        let answer = await MusicCore.run { PieceCore(piece: id).send(.labels) }
        guard let read = PieceLabelsAnswer.read(answer, of: "labels") else { return }
        showLabels(read.labels)
    }

    /// The labelled places kept and their signs drawn over the notes. Changes `labels.places` and the page's signs.
    private func showLabels(_ answer: PieceLabelsAnswer) {
        labels.places = answer
        score.showLabelMarks(answer.places.map { place in
            ScoreLabelMark(place: place.ticks, text: PolkaLabelWords.sign(place.names), spoken: labelSpoken(place))
        })
    }

    /// What a screen reader says of a labelled place's sign: «Метка: сексты, такты 10–13».
    func labelSpoken(_ place: PieceLabelsAnswer.Place) -> String {
        let named = text.format("polkaPiece.label.sign.spoken", place.names.joined(separator: ", "))
        let at = place.bars.map { bars($0.lowerBound, $0.upperBound) }
        return [named, at].compactMap { $0 }.joined(separator: ", ")
    }

    // MARK: - Putting and taking off

    /// A chip of «Метка приёма»: the label put on the chosen place, or taken off it. Changes the piece's labels.
    func toggleLabel(_ name: String) {
        guard let place = placeTicks else { return }
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        let on = labels.places.names(at: place).contains(name)
        let edit = facadeRequest(on ? Self.labelOff(name, place) : Self.labelOn(name, place, now: Date()))
        Task { _ = await editLabels(edit) }
    }

    /// «Снять метку с этого места» of a sign's menu: the label taken off, told with «Вернуть». Changes the piece's
    /// labels and the notice.
    func takeLabelOff(_ name: String, from place: Range<Double>) {
        closeLabelMenu()
        let edit = facadeRequest(Self.labelOff(name, place))
        Task {
            guard let step = await editLabels(edit) else { return }
            labels.taken = step
            show(PolkaSessionNotice(text: text["polkaPiece.label.removed"], undoesLabel: true))
        }
    }

    /// «Вернуть» after «Метка снята»: the piece's labels as they were before it, while nothing changed them since
    /// (music-core refuses the step then, and its words say so). Changes the piece's labels and the notice.
    func putLabelBack() {
        closeNotice()
        guard let taken = labels.taken else { return }
        labels.taken = nil
        let edit = facadeRequest(["restore": taken.previous.map(\.fields), "expected": taken.state.map(\.fields)])
        Task { _ = await editLabels(edit) }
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
    /// catalogue told; answers what the piece keeps after it and kept before. A refusal is said in a notice, in
    /// music-core's words, and answers nil.
    private func editLabels(_ request: String) async -> (state: [PlaceLabelEntry], previous: [PlaceLabelEntry])? {
        let id = piece.id
        let answer = await MusicCore.run { PieceCore(piece: id).send(.labelsEdit, request) }
        guard let read = PieceLabelsAnswer.read(answer, of: "labels.edit") else {
            if let refused = facadeObject(answer)?["message"] as? String { show(PolkaSessionNotice(text: refused)) }
            return nil
        }
        showLabels(read.labels)
        if let file = piece.file { await labels.catalogue?.keep(file, labels: read.state) }
        if let walk = labels.walk { await readNext(after: walk) }
        return (read.state, read.previous)
    }

    // MARK: - The sign's menu

    /// A sign on the sheet touched, or its element by VoiceOver (PolkaPieceLabelElements): its place becomes the
    /// screen's place, as a phrase's number chooses its phrase, and the sign's menu opens beside it; a second touch
    /// of the same sign closes the menu. Changes the place and `labels.menu`.
    func labelTapped(_ place: Range<Double>, at sign: CGRect) {
        guard labels.menu?.place != place else { return closeLabelMenu() }
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        labels.menu = PolkaPieceLabelsModel.Menu(place: place, sign: sign)
        if placeTicks != place { Task { await score.select(place.lowerBound, place.upperBound, replaces: true) } }
    }

    /// The sign's menu closed.
    func closeLabelMenu() {
        if labels.menu != nil { labels.menu = nil }
    }

    /// The place changed or the pages moved: a menu of a sign of another place, or of a sign that has moved, goes.
    func labelMenuFollows(pagesMoved: Bool) {
        guard let menu = labels.menu, pagesMoved || menu.place != placeTicks else { return }
        closeLabelMenu()
    }

    // MARK: - Walking a label

    /// The walk along a label, while the screen's place is the walk's place (`PolkaLabelWalk.holds`): then the open
    /// strip offers the walk's ways on, and the piece keeps neither this place as the one it was left at nor its
    /// phrase to go on from.
    var labelWalk: PolkaLabelWalk? {
        labels.walk.flatMap { $0.holds(placeTicks) ? $0 : nil }
    }

    /// The piece opened from a label, or the walk came to another place of it: the place becomes the screen's as a new
    /// place does (the way back in its notice and, while the walk holds the place, in the open strip; the repeat on,
    /// the speed the piece's own), the notes go there and the strip opens with the walk's ways on. Changes the place,
    /// the repeat, `labels.walk` and the strip.
    func arrive(at walk: PolkaLabelWalk) async {
        labels.walk = walk
        labels.next = nil
        labels.cursorBefore = player.tick
        let place = walk.place.ticks
        await score.select(place.lowerBound, place.upperBound, replaces: true)
        guard labelWalk != nil else { return }
        if !player.cycle { player.apply(.cycle) }
        await score.reveal(place.lowerBound)
        strip.take(.pieceOpened)
        await readNext(after: walk)
    }

    /// Whether the open strip offers «Вернуть прежнее»: a label's walk holds the place, and there is a step to take
    /// back.
    var walkBringsBack: Bool {
        labelWalk != nil && score.selectionModel.steps.canUndo
    }

    /// «Вернуть прежнее» of the open strip while a label's walk holds the place (kit «Метки приёмов»: «в полосе есть
    /// «Вернуть прежнее»»; brief 4.11.11): the place before the walk came and the cursor where it stood, as the new
    /// place's notice brings them back (`bringBack`). Changes the place and the cursor.
    func bringBackFromWalk() {
        guard walkBringsBack else { return }
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        bringPlaceBack(cursor: labels.cursorBefore)
    }

    /// «Следующее место с меткой»: in this piece the walk comes to it here; a place of another piece is `open`ed by
    /// the library. Changes the place, or leaves the piece.
    func walkOn(open: (PolkaLabelArrival) -> Void) {
        guard var walk = labelWalk, let next = labels.next else { return }
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        walk.place = next.place
        if next.otherPiece == nil {
            Task { await arrive(at: walk) }
        } else {
            open(.walk(walk))
        }
    }

    /// The place after the walk's read from the library's catalogue, with its bars and, in another piece, that
    /// piece's title; none after the last place. Changes `labels.next`.
    private func readNext(after walk: PolkaLabelWalk) async {
        guard let catalogue = labels.catalogue else { return }
        var shown: PolkaPieceLabelsModel.Next?
        if let next = await catalogue.next(of: walk.label, order: walk.order, after: walk.place) {
            if !next.otherPiece {
                shown = .init(place: next.place, bars: labels.places.place(at: next.place.ticks)?.bars)
            } else if let file = catalogue.file(of: next.project) {
                let title = catalogue.library.entries.first { $0.url == file }?.title ?? ProjectFiles.title(of: file.lastPathComponent)
                let bars = await LabelCatalogue.places(in: file)?.place(at: next.place.ticks)?.bars
                shown = .init(place: next.place, bars: bars, otherPiece: title)
            }
        }
        guard labels.walk == walk else { return }
        if labels.next != shown { labels.next = shown }
    }
}
