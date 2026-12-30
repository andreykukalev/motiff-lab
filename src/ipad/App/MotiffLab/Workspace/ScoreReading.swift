import Combine
import Foundation

/// «Помощь в чтении» on the score (2.0 stage 3; canvas B-22, B-107): music-core asked on its own thread for the chosen
/// place's reference notes and signs, the page told what to draw, the names and the signs following the place. A type
/// of its own that the controller holds (`ScoreController.reading`), with the state it writes (`model`).
@MainActor
final class ScoreReading {
    /// Whether the names show, the names drawn and the signs explained: what the panels show.
    let model = ReadingHelpModel()
    private weak var score: ScoreController?
    private var following: AnyCancellable?

    /// Holds `score` and from now follows its chosen place (`placeChanged`). Once, by the controller that holds this.
    func follow(_ score: ScoreController) {
        self.score = score
        following = score.selectionModel.$selection.map { $0.map { [$0.onset, $0.end] } }.removeDuplicates().dropFirst()
            .sink { [weak self] _ in self?.placeChanged() }
    }

    /// «Подписи опорных нот» turned on or off: the names of the chosen place's reference notes drawn, or taken away.
    func showAnchors(_ on: Bool) {
        model.turnAnchors(on)
        Task { await sendNow() }
    }

    /// The chosen place changed: the names are read for the new one, and its signs when next asked.
    private func placeChanged() {
        model.forgetSigns()
        Task {
            await score?.scorePage.send(.signFrame, [String: Any]())
            if model.anchorsOn { await sendNow() }
        }
    }

    /// The page told after each render and as the switch or the place changes: the reference notes' names for the
    /// chosen place in the key shown, read from music-core on its thread; none while the switch is off, without a
    /// place, or in sight-reading's own layer (the page hides them there).
    func sendNow() async {
        guard let score else { return }
        guard let piece = score.piece, model.anchorsOn, let place = score.selectionModel.selection else {
            if model.anchorsOn { _ = model.answered([], to: model.ask()) }
            return await score.scorePage.send(.anchors, ["names": [[String: Any]]()])
        }
        let number = model.ask()
        let anchors = await PieceCore(piece: piece.id).anchors(of: place.onset..<place.end, moved: score.semitonesShown)
        guard score.piece?.id == piece.id, model.answered(anchors, to: number) else { return }
        await score.scorePage.send(.anchors, ["names": model.anchors.map { ["id": $0.noteId, "text": $0.name] }])
    }

    /// «Объяснить знаки в этих тактах»: music-core's list of the signs drawn in the chosen place's bars, in the key
    /// shown (`understand`'s "signs"), read on its thread. An answer that comes after the place changed is left.
    func readSigns() async {
        guard let score, let piece = score.piece, let place = score.selectionModel.selection else { return show([]) }
        let request = facadeRequest(KeyChoice.fields(["naming": DeviceSettings.shared["notes.naming"]], moved: score.semitonesShown))
        let id = piece.id
        let answer = await MusicCore.run { PieceCore(piece: id).send(.understand, request) }
        // Another place chosen meanwhile asks for its own signs: this answer is the old place's (review of #1081).
        guard score.piece?.id == id, let now = score.selectionModel.selection, now.onset == place.onset, now.end == place.end else { return }
        show(Understanding(answer: answer)?.signs ?? [])
    }

    /// The signs read, and the frame gone from the notes when it was round one of others.
    private func show(_ signs: [Understanding.Sign]) {
        if model.show(signs: signs) { unframe() }
    }

    /// A sign's explanation chosen (or let go): the page frames the sign in the notes and brings it into view. A sign
    /// every line starts with is looked for on the line of the place's start.
    func chooseSign(_ index: Int) {
        let sign = model.choose(sign: index)
        let tick = sign?.tick ?? score?.selectionModel.selection?.onset
        Task { await score?.scorePage.send(.signFrame, ["kind": sign?.kind as Any? ?? NSNull(), "tick": tick as Any? ?? NSNull()]) }
    }

    /// The tools closed: no sign stays framed.
    func closeSigns() {
        model.forgetSigns()
        unframe()
    }

    private func unframe() {
        Task { await score?.scorePage.send(.signFrame, [String: Any]()) }
    }
}

extension PieceCore {
    /// The reference notes of a stretch, named as the musician reads them, in the key shown (`semitones` from the written
    /// one); none where music-core gave no answer.
    @MainActor
    func anchors(of span: Range<Double>, moved semitones: Int) async -> [ReadingAnchorsAnswer.Anchor] {
        let fields: [String: Any] = ["span": ["onset": Int(span.lowerBound), "end": Int(span.upperBound)], "naming": DeviceSettings.shared["notes.naming"]]
        return await readingAnchors(facadeRequest(KeyChoice.fields(fields, moved: semitones))).value?.anchors ?? []
    }
}
