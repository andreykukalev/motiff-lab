import SwiftUI

/// `reading.anchors` (facade contract 18, 2.0 stage 3): the reference notes of a passage, each with its name as the
/// staff writes it and why it is one ("first", "leap", "ledger"). Inferred: the app's choice of notes, never the notes'.
struct ReadingAnchorsAnswer: Decodable, Equatable, Sendable {
    struct Anchor: Decodable, Equatable, Sendable {
        let noteId: String
        let name: String
        let hand: String
        let reasons: [String]
    }

    let anchors: [Anchor]
    let handsInferred: Bool
}

/// «Помощь в чтении» (2.0 stage 3; brief 4.5.7 and 4.5.8; canvas B-22, B-107): whether the reference notes' names show
/// for the chosen place, and the signs of its bars with the one whose explanation is chosen. Which notes and which
/// signs is music-core's (`reading.anchors`, `understand`); the page draws the names at the notes and a frame round the
/// sign (`ScoreController.sendReadingNow`). Nothing here is saved: the names show until the musician turns them off or
/// leaves the piece. Free (on the device).
@MainActor
final class ReadingHelpModel: ObservableObject {
    /// «Подписи опорных нот» is on.
    @Published private(set) var anchorsOn = false
    /// The names drawn now, for the place they were read for; none while off or before music-core answered.
    @Published private(set) var anchors: [ReadingAnchorsAnswer.Anchor] = []
    /// The signs of the chosen place's bars; nil until read, and after the place changed.
    @Published private(set) var signs: [Understanding.Sign]?
    /// The sign whose explanation is chosen, by its place in `signs`; nil for none.
    @Published private(set) var chosenSign: Int?
    private var asked = 0

    /// Another piece: nothing of the last one's.
    func open() {
        anchorsOn = false
        anchors = []
        forgetSigns()
    }

    /// «Подписи опорных нот» turned; off, the names go at once.
    func turnAnchors(_ on: Bool) {
        anchorsOn = on
        if !on { anchors = [] }
    }

    /// A call for the names begins; its number tells an answer to an older one (`answered`).
    func ask() -> Int {
        asked += 1
        return asked
    }

    /// music-core's names for the call `number`: kept while the switch is still on and no later call was made; true
    /// when they are the ones to draw.
    func answered(_ found: [ReadingAnchorsAnswer.Anchor], to number: Int) -> Bool {
        guard number == asked, anchorsOn else { return false }
        anchors = found
        return true
    }

    /// The signs read for the place.
    func show(signs: [Understanding.Sign]) {
        self.signs = signs
        chosenSign = nil
    }

    /// A sign's row chosen, or chosen again, which lets it go: the sign to frame, nil for none.
    func choose(sign index: Int) -> Understanding.Sign? {
        chosenSign = chosenSign == index ? nil : index
        return chosenSign.flatMap { signs?.indices.contains($0) == true ? signs?[$0] : nil }
    }

    /// The place changed or the signs' panel closed: its signs are read again when next asked, and none is chosen.
    func forgetSigns() {
        signs = nil
        chosenSign = nil
    }
}

/// ScoreController's part of «Помощь в чтении»: music-core asked on its own thread, the page told what to draw.
extension ScoreController {
    /// «Подписи опорных нот» turned on or off: the names of the chosen place's reference notes drawn, or taken away.
    func showAnchors(_ on: Bool) {
        reading.turnAnchors(on)
        Task { await sendReadingNow() }
    }

    /// The chosen place changed: the names are read for the new one, and its signs when next asked.
    func readingFollowsPlace() {
        reading.forgetSigns()
        Task {
            await scorePage.send(.signFrame, [String: Any]())
            if reading.anchorsOn { await sendReadingNow() }
        }
    }

    /// The page told after each render and as the switch or the place changes: the reference notes' names for the
    /// chosen place in the key shown, read from music-core on its thread; none while the switch is off, without a
    /// place, or in sight-reading's own layer (the page hides them there).
    func sendReadingNow() async {
        guard let piece, reading.anchorsOn, let place = selectionModel.selection else {
            if reading.anchorsOn { _ = reading.answered([], to: reading.ask()) }
            return await scorePage.send(.anchors, ["names": [[String: Any]]()])
        }
        let number = reading.ask()
        let fields: [String: Any] = ["span": ["onset": Int(place.onset), "end": Int(place.end)], "naming": DeviceSettings.shared["notes.naming"]]
        let answer = await PieceCore(piece: piece.id).readingAnchors(facadeRequest(KeyChoice.fields(fields, moved: semitonesShown)))
        guard self.piece?.id == piece.id, reading.answered(answer.value?.anchors ?? [], to: number) else { return }
        await scorePage.send(.anchors, ["names": reading.anchors.map { ["id": $0.noteId, "text": $0.name] }])
    }

    /// «Объяснить знаки в этих тактах»: music-core's list of the signs drawn in the chosen place's bars, in the key
    /// shown (`understand`'s "signs"), read on its thread.
    func readSigns() async {
        guard let piece, selectionModel.selection != nil else { return reading.show(signs: []) }
        let request = facadeRequest(KeyChoice.fields(["naming": DeviceSettings.shared["notes.naming"]], moved: semitonesShown))
        let id = piece.id
        let answer = await MusicCore.run { PieceCore(piece: id).send(.understand, request) }
        guard self.piece?.id == id else { return }
        reading.show(signs: Understanding(answer: answer)?.signs ?? [])
    }

    /// A sign's explanation chosen (or let go): the page frames the sign in the notes and brings it into view. A sign
    /// every line starts with is looked for on the line of the place's start.
    func chooseSign(_ index: Int) {
        let sign = reading.choose(sign: index)
        let tick = sign?.tick ?? selectionModel.selection?.onset
        Task { await scorePage.send(.signFrame, ["kind": sign?.kind as Any? ?? NSNull(), "tick": tick as Any? ?? NSNull()]) }
    }

    /// The signs' panel closed: no sign stays framed.
    func closeSigns() {
        reading.forgetSigns()
        Task { await scorePage.send(.signFrame, [String: Any]()) }
    }
}
