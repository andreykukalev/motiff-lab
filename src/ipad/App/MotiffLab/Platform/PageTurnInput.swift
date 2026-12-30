import UIKit

// What turns the pages in «По страницам» on both views (ADR 0036 section 3, spec score-reading §4.1; v1.7 e-3 on the
// notes, e-4 on the PDF): the keys and pedals and the gestures over the pages' view. Each view decides when they turn
// and what a turn does (ScoreController's ScorePaging.swift, the PDF's PdfPaging.swift); nothing here knows either view.

/// The keys and page-turner pedals (which act as keyboards): the right and down arrows and Page Down forward, the left and
/// up arrows and Page Up back. Each view that takes them holds one (`pageKeys`), which says whether they turn and what a
/// turn does, and hands it its key commands and their presses: UIKit asks the view itself.
@MainActor
final class PageTurnKey {
    static let keys: [(input: String, by: Int)] = [
        (UIKeyCommand.inputRightArrow, 1), (UIKeyCommand.inputDownArrow, 1), (UIKeyCommand.inputPageDown, 1),
        (UIKeyCommand.inputLeftArrow, -1), (UIKeyCommand.inputUpArrow, -1), (UIKeyCommand.inputPageUp, -1),
    ]

    /// Which way a key turns; 0 for any other.
    static func by(_ input: String?) -> Int {
        keys.first { $0.input == input }?.by ?? 0
    }

    /// Esc, and Cmd+. as everywhere on Apple's systems that cancels: they leave what shows the pages alone.
    static let leaveKeys: [(input: String, modifiers: UIKeyModifierFlags)] = [(UIKeyCommand.inputEscape, []), (".", .command)]

    /// The leave keys' commands calling `action`, the view's, ahead of the system's own.
    static func leaveCommands(_ action: Selector) -> [UIKeyCommand] {
        leaveKeys.map { key in
            let command = UIKeyCommand(input: key.input, modifierFlags: key.modifiers, action: action)
            command.wantsPriorityOverSystemBehavior = true
            return command
        }
    }

    /// Space calling `action`, the view's, ahead of the system's scrolling by it: it plays and stops (kit rules, «Зоны касания
    /// и жесты»). None while a field is typed in.
    func playCommand(_ action: Selector) -> [UIKeyCommand] {
        guard !typing() else { return [] }
        let space = UIKeyCommand(input: " ", modifierFlags: [], action: action)
        space.wantsPriorityOverSystemBehavior = true
        return [space]
    }

    /// Cmd-Z calling `back` and Shift-Cmd-Z calling `again`, the view's: the stylus's steps (behavior.md, 4.11.9). None while a
    /// field is typed in, which has its own.
    func stepCommands(back: Selector, again: Selector) -> [UIKeyCommand] {
        guard !typing() else { return [] }
        let steps: [(action: Selector, modifiers: UIKeyModifierFlags)] = [(back, .command), (again, [.command, .shift])]
        return steps.map { step in
            let command = UIKeyCommand(input: "z", modifierFlags: step.modifiers, action: step.action)
            command.wantsPriorityOverSystemBehavior = true
            return command
        }
    }

    /// The stylus's steps for the iPad's own gestures, three fingers to the left and to the right, and for the keyboard: the view's
    /// `undoManager`.
    let steps = StepsUndo()

    /// A key of `stepCommands` pressed.
    func stepped(back: Bool) {
        if back, steps.canUndo { steps.undo() }
        if !back, steps.canRedo { steps.redo() }
    }

    /// Whether the keys turn the pages now, and the turn a key asks for (ScoreController, PdfController.attachTurns).
    var turns: () -> Bool = { false }
    var turned: (Int) -> Void = { _ in }
    /// Whether a field has the focus now, which keeps its keys (the interface's typing; the old one's: TypingFocus.swift).
    private let typing: () -> Bool

    init(typing: @escaping () -> Bool) {
        self.typing = typing
    }

    /// The view's key commands: its `own`, and while `turns` and nothing is typed in, the page-turn keys calling `action`
    /// (the view's, which hands the press to `press`) first, ahead of the system's scrolling by the same keys, and none of
    /// its own by the same keys, so no key moves the pages without the view knowing which it shows (PDFView's arrows). A
    /// field with the focus is the first responder instead, so its keys stay its own.
    func commands(_ own: [UIKeyCommand]?, action: Selector) -> [UIKeyCommand] {
        let own = own ?? []
        guard turns(), !typing() else { return own }
        let inputs = Set(Self.keys.map(\.input))
        let ours = Self.keys.map { key in
            let command = UIKeyCommand(input: key.input, modifierFlags: [], action: action)
            command.wantsPriorityOverSystemBehavior = true
            return command
        }
        return ours + own.filter { !($0.modifierFlags.isEmpty && inputs.contains($0.input ?? "")) }
    }

    /// A page-turn key pressed: the turn it asks for.
    func press(_ command: UIKeyCommand) {
        turned(Self.by(command.input))
    }
}

/// What a page-turn key or pedal does on the notes (behavior.md, «Педаль и клавиатура», 4.2.3): in the window «Падающие ноты» it goes
/// to the next or the previous place, however the pages turn; outside it, it turns the page in «По страницам»; in
/// «Лентой» the keys are not the notes' (nil).
enum PageKeyUse: Equatable {
    case turn, place

    static func of(turnsPages: Bool, places: Bool) -> PageKeyUse? {
        places ? .place : turnsPages ? .turn : nil
    }
}

/// The gestures over the pages' view that turn them: where the view has no row of its own a finger moves (the PDF; on the
/// notes the finger moves the row of pages itself, ipad-page/page-turning.ts, v1.7.1), a swipe left or right by what
/// scrolls the pages (`follow`: the same pointers and fingers as the scroll view's pan, so a stroke of the pen never
/// turns), while the view says so (`swipes`); and two fingers tapped twice, which bring the chosen size back. No tap of
/// one finger turns: it is the page's own. Each recognises beside every other gesture.
@MainActor
final class PageTurnGestures: NSObject, UIGestureRecognizerDelegate {
    private let forward = UISwipeGestureRecognizer()
    private let back = UISwipeGestureRecognizer()
    private let restore = UITapGestureRecognizer()
    /// Whether a swipe turns now, and whether two fingers tapped twice bring the size back.
    var swipes: () -> Bool = { false }
    var restores: () -> Bool = { false }
    /// Whether a touch at a point, in the view's coordinates, is the view's own to begin with: a selection's or a
    /// playhead's handle on the notes (PLAY-02, SEL-04), whose drag is never a turn.
    var refuses: (CGPoint) -> Bool = { _ in false }
    var turned: (Int) -> Void = { _ in }
    /// A turn past the last view (1) or the first (-1): the piece read at sight gives way to its neighbour (PolkaSightInTurn).
    var past: (_ by: Int) -> Void = { _ in }
    var restored: () -> Void = {}
    /// The finger, a wheel or a trackpad begins to scroll the pages.
    var scrolled: () -> Void = {}
    /// The finger on the pages now has turned them already: one way of it turns once, whichever of the swipe and the flick
    /// is told first.
    private var swept = false

    /// Over `view`: the two fingers' double tap; with `swipes`, the swipes.
    func attach(to view: UIView, swipes: Bool) {
        forward.direction = .left
        back.direction = .right
        restore.numberOfTouchesRequired = 2
        restore.numberOfTapsRequired = 2
        restore.cancelsTouchesInView = false
        forward.addTarget(self, action: #selector(swiped(_:)))
        back.addTarget(self, action: #selector(swiped(_:)))
        restore.addTarget(self, action: #selector(tapped))
        let recognizers: [UIGestureRecognizer] = (swipes ? [forward, back] : []) + [restore]
        for recognizer in recognizers {
            recognizer.delegate = self
            view.addGestureRecognizer(recognizer)
        }
    }

    /// The swipes take the pointers and fingers the scroll view's pan takes (InkInput.apply), and its beginning is told.
    func follow(_ pan: UIPanGestureRecognizer) {
        pan.addTarget(self, action: #selector(panned(_:)))
        for swipe in [forward, back] {
            swipe.allowedTouchTypes = pan.allowedTouchTypes
            swipe.numberOfTouchesRequired = pan.minimumNumberOfTouches
        }
    }

    @objc private func swiped(_ recognizer: UISwipeGestureRecognizer) {
        sweep(recognizer.direction == .left ? 1 : -1)
    }

    /// The pages flicked at a finger's `speed` (SheetTouch): a flick turns from any distance (kit rules, «Зоны касания и
    /// жесты»), a shorter one than UIKit's swipe too.
    func flicked(_ speed: CGVector) {
        guard abs(speed.dx) > abs(speed.dy), swipes() else { return }
        sweep(speed.dx < 0 ? 1 : -1)
    }

    private func sweep(_ by: Int) {
        guard !swept else { return }
        swept = true
        turned(by)
    }

    @objc func panned(_ pan: UIPanGestureRecognizer) {
        if pan.state == .began { scrolled() }
    }

    @objc private func tapped() {
        restored()
    }

    /// A swipe takes no touch the view refuses (`refuses`).
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        swept = false
        return gestureRecognizer === restore || !refuses(touch.location(in: gestureRecognizer.view))
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        gestureRecognizer === restore ? restores() : swipes()
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }
}
