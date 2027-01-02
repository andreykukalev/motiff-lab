import UIKit

/// The stylus on one of the piece's sheets, the notes (ScoreStylus) or a PDF's pages (PdfStylus): what it has there, and what is the
/// same on both (behavior.md, 4.11.9). Its steps are taken back and done again by the buttons over the pencil's sign, the iPad's gestures and
/// the keyboard, its tool changes by the palette at the tip and the Pencil's own gestures, and what the hand did just before it is
/// put back.
@MainActor
protocol SheetStylus: StepsKeeper, PieceWorkKeeping {
    /// The sheet's pen; nil before the stylus follows its sheet, as `ink` is.
    var pen: (any PenHolder)? { get }
    var ink: InkInput? { get }
    /// The hand beside the stylus: what it does on the sheet is put back when the stylus comes at once after it.
    var hand: StylusHand { get }
    /// The side its sign, «назад» and «вперёд» keep.
    var side: StylusSide { get }
    /// The pencil's panel over the sheet, and what a touch of the paper takes away.
    var panel: PencilPanel { get }
    /// The palette at its tip, and the one hint of it.
    var palette: StylusPalette { get }
    var hint: StylusHint { get }
    var tells: StylusTells { get }
    /// It leads something of the sheet now, and so opens no palette.
    var leading: Bool { get }
    /// The stroke leads something or opens the palette, and leaves nothing.
    func leads()
    /// Who writes may be another now: who takes a touch follows.
    func applyInput()
}

/// What the stylus tells the piece's screen.
struct StylusTells {
    /// A step was taken back or done again, for who cannot see it.
    var said: (InkStep.Kind, InkHistory.Move) -> Void = { _, _ in }
    /// A line the musician wrote could not be kept, and is gone.
    var lost: () -> Void = {}
}

extension SheetStylus {
    /// The stylus was used here; from the first time on a finger writes no more.
    func uses() {
        guard !StylusHand.used else { return }
        UserDefaults.standard.set(true, forKey: StylusHand.usedKey)
        applyInput()
    }

    /// The pencil is turned on, and its sign takes its side, unless it stands there already, as it does where the stylus writes at once.
    func signComes() {
        if !StylusAtOnce.shared.on || pen?.penOn != true { side.settle() }
    }

    var canGoBack: Bool { pen.map { $0.penOn && $0.canUndo } ?? false && ink?.rests != true }
    var canGoForward: Bool { pen.map { $0.penOn && $0.canRedo } ?? false && ink?.rests != true }

    // The piece's file is settled with every stroke, and as the piece opens again no stroke begins and no step goes (`PieceFileKeeper.rest`).
    var isAtWork: Bool { ink?.down == true }
    func keepLast() async { await pen?.keepLast() }
    func rests(_ on: Bool) { ink?.rests = on }

    /// «Назад»: the last step of the pen's is taken back; again, the one before it.
    func back() {
        if canGoBack { pen?.undo() }
    }

    /// «Вперёд»: the step taken back last is done again.
    func forward() {
        if canGoForward { pen?.redo() }
    }

    /// The palette's eraser.
    func takeEraser() {
        takesTool { $0.choose(.eraser) }
    }

    /// The Pencil's double tap or squeeze on a sheet open for writing: where the stylus points it turns the pencil on, and where it writes
    /// it does as the iPad's Settings say, another tool or the palette at the tip. Nothing where they are off in Settings, nor while a stroke
    /// is written: a finger slips on the barrel then, and the stroke keeps its tool.
    func gestured(_ action: PencilGesture.Action, at pose: PencilPose) {
        guard let pen, let ink, pen.penOn, !ink.down, action != .nothing else { return }
        guard pen.writers.contains(.stylus) else { return panel.turn(true) }
        switch action {
        case .eraser: takesTool { $0.toggleEraser() }
        case .previous: takesTool { $0.choosePrevious() }
        case .palette: palette.squeezed(at: StylusPalette.Tip(at: pose.tip, barrel: pose.barrel))
        case .nothing: return
        }
    }

    /// Another tool is taken in hand.
    private func takesTool(_ choose: (inout PenState) -> Void) {
        guard let pen else { return }
        choose(&pen.pen)
        uses()
    }

    /// The pen made a step, or took one back or did it again: the stylus' first stroke kept with the pencil's panel closed brings the hint.
    func stepped(_ kind: InkStep.Kind, _ move: InkHistory.Move) {
        panel.used()
        if move != .made {
            tells.said(kind, move)
        } else if kind == .stroke, hint.byStylus, !panel.shows {
            hint.wrote()
        }
    }

    /// A stroke of the stylus began, or a finger's: the hand's last touch goes before the stylus alone, and its side learns which hand
    /// holds it. Whether it is the stylus's.
    func came(_ gesture: InkGesture, byPencil: Bool) -> Bool {
        hint.byStylus = byPencil
        panel.writes()
        guard byPencil else { return false }
        hand.stylus(down: true)
        hint.squeezes = gesture.turns && PencilGestures.squeezeOpensPalette
        side.writes(leaning: gesture.lean)
        uses()
        return true
    }
}
