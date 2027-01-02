import SwiftUI

/// The three helps of «Помощь в чтении» (canvas IN-28 to IN-31): one is in the notes at a time.
enum ReadingHelp: CaseIterable {
    case names, fingers, signs
}

/// «Помощь в чтении»: which help was opened last, whether the notes' names and the suggested fingers show, and by which notes the names, and the signs of the
/// chosen place with the one whose explanation is chosen. The names and the signs are music-core's (`reading.anchors`,
/// `understand`); the page draws them (`ScoreReading`). Nothing here is saved: it is as the musician left it until they
/// leave the piece. Free (on the device).
@MainActor
final class ReadingHelpModel: ObservableObject {
    /// The help opened last, the one in the notes; nil before any was, and once the tools are closed.
    @Published private(set) var help: ReadingHelp?
    /// «Показывать в нотах» of «Названия» is on.
    @Published private(set) var namesOn = false
    /// Where the names stand: the musician's place or the piece (canvas TL-03).
    @Published private(set) var namesAt = PolkaShownWhere(rest: .piece)
    /// «Показывать в нотах» of «Пальцы» is on.
    @Published private(set) var fingersOn = false
    /// Where the suggested fingers stand, by the same rule as the names (canvas IN-29).
    @Published private(set) var fingersAt = PolkaShownWhere(rest: .piece)
    /// «Опорные»: by the reference notes alone, not by all.
    @Published private(set) var onlyAnchors = false
    /// The signs of the chosen place's bars; nil until read, and after the place changed.
    @Published private(set) var signs: [Understanding.Sign]?
    /// Each sign's picture out of the notes, in the order of `signs`; nil where the page has none.
    @Published private(set) var pictures: [UIImage?] = []
    /// The sign whose explanation is chosen, by its place in `signs`; nil for none.
    @Published private(set) var chosenSign: Int?
    /// The bar the chosen sign was touched in, where it was the notes that were touched.
    private(set) var touchedAt: Double?
    /// Counts the signs touched in the notes: each brings its row into view, the one chosen already too.
    @Published private(set) var touches = 0
    private var asked = 0

    /// The names or the fingers, whichever was opened last: with the tools closed it is the one in the notes, where both are on.
    private var recent = ReadingHelp.names

    /// Whether the names are in the notes now: not while another help is.
    var namesShown: Bool { namesOn && (help ?? (fingersOn ? recent : .names)) == .names }
    /// Whether the suggested fingers are.
    var fingersShown: Bool { fingersOn && (help ?? (namesOn ? recent : .fingers)) == .fingers }

    /// The names or the fingers, whichever is in the notes now; nil for neither.
    var inNotes: ReadingHelp? { namesShown ? .names : fingersShown ? .fingers : nil }

    /// Another piece: nothing of the last one's.
    func open() {
        help = nil
        namesOn = false
        namesAt = PolkaShownWhere(rest: .piece)
        fingersOn = false
        fingersAt = PolkaShownWhere(rest: .piece)
        onlyAnchors = false
        forgetSigns()
    }

    /// `help` is the one in the notes now; false where it was already.
    func turn(to help: ReadingHelp?) -> Bool {
        guard help != self.help else { return false }
        self.help = help
        if let help, help != .signs { recent = help }
        return true
    }

    func turnNames(_ on: Bool) { namesOn = on }

    func showNames(at stretch: PolkaShownWhere.Stretch) { namesAt.choose(stretch) }

    /// The musician chose a place.
    func placeChosen() {
        namesAt.placeChosen()
        fingersAt.placeChosen()
    }

    func turnFingers(_ on: Bool) { fingersOn = on }

    func showFingers(at stretch: PolkaShownWhere.Stretch) { fingersAt.choose(stretch) }

    func name(onlyAnchors: Bool) { self.onlyAnchors = onlyAnchors }

    /// A call for the names begins; its number tells an answer to an older one (`isLast`).
    func ask() -> Int {
        asked += 1
        return asked
    }

    /// Whether no later call was made than the call `number`.
    func isLast(_ number: Int) -> Bool { number == asked }

    /// The signs read for the place; the same ones, as the panel is opened again on them or notes are named another way,
    /// keep the one chosen.
    func show(signs: [Understanding.Sign]) {
        guard signs != self.signs else { return }
        let same = self.signs?.elementsEqual(signs) { $0.kind == $1.kind && $0.tick == $1.tick } == true
        if !same { forgetSigns() }
        self.signs = signs
    }

    /// The pictures of `signs`, if they are the ones shown still.
    func show(pictures: [UIImage?], of signs: [Understanding.Sign]) {
        if signs == self.signs { self.pictures = pictures }
    }

    /// A sign's row chosen, or chosen again, which lets it go.
    func choose(sign index: Int) {
        chosenSign = chosenSign == index ? nil : index
        touchedAt = nil
    }

    /// The sign touched in the notes of the bar at `tick`: its row is the one chosen.
    func touched(sign index: Int, at tick: Double) {
        guard signs?.indices.contains(index) == true else { return }
        chosenSign = index
        touchedAt = tick
        touches += 1
    }

    /// The sign to frame in the notes, and the tick of its bar where it has one; nil for none.
    var framed: (sign: Understanding.Sign, tick: Double?)? {
        guard help == .signs, let chosenSign, let signs, signs.indices.contains(chosenSign) else { return nil }
        return (signs[chosenSign], touchedAt ?? signs[chosenSign].tick)
    }

    /// The place changed: its signs are read again when next asked, and none is chosen.
    func forgetSigns() {
        signs = nil
        pictures = []
        chosenSign = nil
        touchedAt = nil
    }
}
