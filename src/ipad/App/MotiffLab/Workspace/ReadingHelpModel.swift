import SwiftUI

/// «Помощь в чтении» (2.0 stage 3; brief 4.5.7 and 4.5.8; canvas B-22, B-107): whether the reference notes' names show
/// for the chosen place, and the signs of its bars with the one whose explanation is chosen. Which notes and which
/// signs is music-core's (`reading.anchors`, `understand`); the page draws the names at the notes and a frame round the
/// sign (`ScoreReading.sendNow`). Nothing here is saved: the names show until the musician turns them off or
/// leaves the piece. Free (on the device).
@MainActor
final class ReadingHelpModel: ObservableObject {
    /// The panel's sections, in the order of its row (canvas IN-29).
    enum Section: String, CaseIterable, Sendable {
        case names, fingers, signs
    }

    /// The section shown, kept while the piece is open.
    @Published var section = Section.names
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
        section = .names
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

    /// The place changed or «Знаки» left: its signs are read again when next asked, and none is chosen.
    func forgetSigns() {
        signs = nil
        chosenSign = nil
    }
}
