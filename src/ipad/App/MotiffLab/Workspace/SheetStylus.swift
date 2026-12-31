import UIKit

/// The stylus on one of the piece's sheets, the notes (ScoreStylus) or a PDF's pages (PdfStylus): what it has there, and what is the
/// same on both (behavior.md, 4.11.9). Its steps are taken back and done again by the buttons on the margin, the iPad's gestures and
/// the keyboard, its tool changes by the palette at the tip and the Pencil's own gestures, and what the hand did just before it is
/// put back.
@MainActor
protocol SheetStylus: StepsKeeper, PieceWorkKeeping {
    /// The sheet's pen; nil before the stylus follows its sheet, as `ink` is.
    var pen: (any PenHolder)? { get }
    var ink: InkInput? { get }
    /// The hand beside the stylus: what it does on the sheet is put back when the stylus comes at once after it.
    var hand: StylusHand { get }
    /// «Назад», «вперёд» and the eraser's sign beside the sheet.
    var margin: StylusMargin { get }
    /// The palette at its tip, and the one hint of it.
    var palette: StylusPalette { get }
    var hint: StylusHint { get }
    /// A step was taken back or done again, for who cannot see it.
    var said: (InkStep.Kind, InkHistory.Move) -> Void { get }
    /// The pen made a step, or took one back or did it again: what offers to take back the step before is over.
    var steppedOn: () -> Void { get }
    /// It leads something of the sheet now, and so opens no palette.
    var leading: Bool { get }
    /// The stroke leads something or opens the palette, and leaves nothing.
    func leads()
}

extension SheetStylus {
    /// Whether a stylus has written on this iPad since 2.0: an eraser chosen before it, by the old pen or by a finger, is none of its.
    static var used: Bool { UserDefaults.standard.bool(forKey: ScoreStylus.usedKey) }

    /// The stylus was used here.
    func uses() {
        UserDefaults.standard.set(true, forKey: ScoreStylus.usedKey)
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

    /// The eraser's sign tapped: the stylus writes again with what it wrote with before the eraser.
    func leaveEraser() {
        pen?.pen.writeOnChoosing()
    }

    /// The palette's eraser.
    func takeEraser() {
        takesTool { $0.choose(.eraser) }
    }

    /// The Pencil's double tap or squeeze on a sheet open for writing, as the iPad's Settings say: another tool, only while the pencil is
    /// on, or the palette at the tip, which turns it on too. None while a stroke is written: a finger slips on the barrel then, and the stroke keeps its tool.
    func gestured(_ action: PencilGesture.Action, at pose: PencilPose) {
        guard let pen, let ink, pen.penOn, !ink.down else { return }
        switch action {
        case .eraser where pen.fingerOn: takesTool { $0.toggleEraser() }
        case .previous where pen.fingerOn: takesTool { $0.choosePrevious() }
        case .palette: palette.squeezed(at: StylusPalette.Tip(at: pose.tip, barrel: pose.barrel))
        case .eraser, .previous, .nothing: return
        }
    }

    /// Another tool is taken in hand; the eraser's sign finds its place on the margin.
    private func takesTool(_ choose: (inout PenState) -> Void) {
        guard let pen else { return }
        choose(&pen.pen)
        uses()
        if pen.tool == .eraser, !margin.shows { Task { await margin.place() } }
    }

    /// The pen made a step, or took one back or did it again: the margin has its buttons, seen where the pencil's capsule is not
    /// (PolkaStylusMargin), and the stylus' very first stroke brings the hint.
    func stepped(_ kind: InkStep.Kind, _ move: InkHistory.Move) {
        steppedOn()
        Task { await margin.show() }
        if move != .made {
            said(kind, move)
        } else if kind == .stroke, hint.byStylus {
            hint.wrote()
        }
    }

    /// Another page shows. The palette stays where the sheet went there for its «назад».
    func pageTurned() {
        Task {
            if !margin.went { palette.sheetChanged() }
            await margin.pageTurned()
        }
    }

    /// A stroke of the stylus began, or a finger's: the hand's last touch goes before the stylus alone, and the margin learns which hand
    /// holds it. Whether it is the stylus's.
    func came(_ gesture: InkGesture, byPencil: Bool) -> Bool {
        hint.byStylus = byPencil
        guard byPencil else { return false }
        hand.stylus(down: true)
        hint.squeezes = gesture.turns && PencilGestures.squeezeOpensPalette
        margin.writes(leaning: gesture.lean)
        uses()
        return true
    }
}
