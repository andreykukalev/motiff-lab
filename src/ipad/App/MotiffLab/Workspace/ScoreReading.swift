import Combine
import UIKit

/// «Помощь в чтении» on the score (canvas IN-28 to IN-31): music-core asked on its own thread for the names of the notes and
/// the signs of the chosen place, the page told what to draw, both following the place. A type of its own that the
/// controller holds (`ScoreController.reading`), with the state it writes (`model`).
@MainActor
final class ScoreReading {
    /// Which help is in the notes, and what it shows there: what the panels show.
    let model = ReadingHelpModel()
    private weak var score: ScoreController?
    private var following: Set<AnyCancellable> = []

    /// Holds `score` and from now follows its chosen place (`placeChanged`), the fingers with it, one a tool took too. Once, by the controller that holds this.
    func follow(_ score: ScoreController) {
        self.score = score
        let selection = score.selectionModel
        selection.$selection.map { $0.map { [$0.onset, $0.end] } }.removeDuplicates().dropFirst()
            .sink { [weak self] _ in self?.placeChanged() }.store(in: &following)
        // On the next turn, once the place told of is set; its notes may be other ones in the same bars.
        selection.$selection.removeDuplicates().dropFirst().sink { [weak score] _ in Task { score?.fingering.follow() } }.store(in: &following)
        // The names are the musician's own place's: the line a tool took by itself leaves the piece named (PolkaToolsLine).
        selection.$chosenPlace.dropFirst().sink { [weak self] place in self?.nameAgain(at: place) }.store(in: &following)
    }

    // MARK: - Which help is in the notes

    /// The panel of `help` opened, or the tools closed (nil): what the other ones drew goes, and what this one was left with is
    /// drawn again. Changes the names, the suggested digits and the sign framed on the page.
    func turn(to help: ReadingHelp?) {
        guard model.turn(to: help) else { return }
        score?.fingering.follow()
        Task {
            await sendNow()
            // «Знаки» reads its signs as it opens (`readSigns`), which draws them.
            if help != .signs { await sendSigns() }
        }
    }

    /// The page told after each render: the names again, and the signs of the notes as they are drawn now (another key).
    func rendered() async {
        await sendNow()
        if model.help == .signs, model.signs != nil { Task { await readSigns() } }
    }

    /// «Показывать в нотах» of «Пальцы» turned on or off.
    func showFingers(_ on: Bool) {
        model.turnFingers(on)
        score?.fingering.follow()
    }

    /// «Выбранное» or «Вся пьеса» of «Пальцы».
    func showFingers(at stretch: PolkaShownWhere.Stretch) {
        model.showFingers(at: stretch)
        score?.fingering.follow()
    }

    // MARK: - The names

    /// «Показывать в нотах» of «Названия» turned on or off.
    func showNames(_ on: Bool) {
        model.turnNames(on)
        Task { await sendNow() }
    }

    /// «Все» or «Опорные».
    func name(onlyAnchors: Bool) {
        model.name(onlyAnchors: onlyAnchors)
        Task { await sendNow() }
    }

    /// «Как называть ноты» changed, and music-core knows it: the names are read again, and the signs that name notes.
    func renamed() {
        Task {
            await sendNow()
            if model.signs != nil { await readSigns() }
        }
    }

    /// «Выбранное» or «Вся пьеса» of «Названия».
    func showNames(at stretch: PolkaShownWhere.Stretch) {
        model.showNames(at: stretch)
        Task { await sendNow() }
    }

    /// The musician's place changed: the names and the fingers go to the new one, the names if they show and are not of the whole piece whatever is chosen.
    private func nameAgain(at place: Range<Double>?) {
        if place != nil { model.placeChosen() }
        // On the next turn, once the place is set: a line a tool took may become the musician's with nothing else changed.
        Task { score?.fingering.follow() }
        guard model.namesShown, !model.namesAt.isPieceAlways else { return }
        Task { await sendNow() }
    }

    /// The place changed, one a tool took too: its signs are read when next asked.
    private func placeChanged() {
        model.forgetSigns()
        Task { await sendSigns() }
    }

    /// The page told as the names, the help or the place change: the names of the notes of the place the musician chose
    /// or of the piece's (`namesAt`), in the key shown, read from music-core on its thread; none while they do not
    /// show. Sight-reading's own layer hides them on the page.
    func sendNow() async {
        guard let score else { return }
        let number = model.ask()
        guard let piece = score.piece, model.namesShown else { return await score.scorePage.send(.noteNames, ["names": [[String: Any]]()]) }
        let place = score.selectionModel.chosen.flatMap { model.namesAt.stretch(hasPlace: true) == .chosen ? $0 : nil }
        let fields = place.map { ["span": ["onset": Int($0.onset), "end": Int($0.end)]] as [String: Any] } ?? [:]
        let answer = await PieceCore(piece: piece.id).readingAnchors(facadeRequest(KeyChoice.fields(fields, moved: score.semitonesShown)))
        // Another place, another way to name or another help meanwhile: their own call draws.
        guard score.piece?.id == piece.id, model.isLast(number) else { return }
        let named = (answer.value?.notes ?? []).filter { $0.anchor || !model.onlyAnchors }
        await score.scorePage.send(.noteNames, ["names": named.map { ["id": $0.id, "text": $0.name] }])
    }

    // MARK: - The signs

    /// The signs drawn in the chosen place's bars, in the key shown (`understand`'s "signs"), read on music-core's thread, and
    /// their pictures out of the notes in the page's ink. An answer that comes after the place changed is left.
    func readSigns() async {
        guard let score, let piece = score.piece, let place = score.selectionModel.selection else { return model.forgetSigns() }
        let request = facadeRequest(KeyChoice.fields([:], moved: score.semitonesShown))
        let id = piece.id
        let answer = await MusicCore.run { PieceCore(piece: id).send(.understand, request) }
        // Another place chosen meanwhile asks for its own signs: this answer is the old place's (review of #1081).
        guard score.piece?.id == id, let now = score.selectionModel.selection, now.onset == place.onset, now.end == place.end else { return }
        model.show(signs: Understanding(answer: answer)?.signs ?? [])
        await sendSigns()
    }

    /// A sign's row chosen (or let go): the page frames the sign in the notes and brings it into view.
    func chooseSign(_ index: Int) {
        model.choose(sign: index)
        Task { await frame(reveal: true) }
    }

    /// A sign touched in the notes: its row is chosen, and the frame goes round it. False for any other touch.
    func took(_ event: PageEvent) -> Bool {
        guard case let .sign(index, tick) = event else { return false }
        model.touched(sign: index, at: tick)
        Task { await frame() }
        return true
    }

    /// The page told which signs a touch may mean and which one is framed: those of «Знаки» while it is the help in the notes,
    /// else none. Changes the pictures of the rows.
    private func sendSigns() async {
        guard let score else { return }
        guard model.help == .signs, let signs = model.signs, let place = score.selectionModel.selection else {
            await score.scorePage.send(.signs, [String: Any]())
            return await frame()
        }
        let scale = max(1, UITraitCollection.current.displayScale)
        let asked: [String: Any] = [
            "signs": signs.map { ["kind": $0.kind, "tick": $0.tick as Any? ?? NSNull()] }, "start": place.onset, "end": place.end,
            "width": Double(PolkaHelpMeasure.pictureWidth), "height": Double(PolkaHelpMeasure.pictureHeight), "scale": Double(scale),
        ]
        let answer = try? await score.scorePage.call(.signs, asked)
        if let pictures = answer as? [Any] { model.show(pictures: pictures.map { pagePicture($0, scale: scale) }, of: signs) }
        await frame()
    }

    /// The frame round the sign chosen, or none; `reveal` turns the notes to it. A sign every line starts with is looked for on the line of the place's start.
    private func frame(reveal: Bool = false) async {
        guard let score else { return }
        guard let framed = model.framed else { return await score.scorePage.send(.signFrame, [String: Any]()) }
        let tick = framed.tick ?? score.selectionModel.selection?.onset
        await score.scorePage.send(.signFrame, ["kind": framed.sign.kind, "tick": tick as Any? ?? NSNull(), "reveal": reveal] as [String: Any])
    }
}
