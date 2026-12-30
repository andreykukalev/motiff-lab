import Foundation

/// One step Undo takes back: the strokes a stroke of the pen or a press of the eraser added, by id, and the strokes the
/// eraser took, whole, as music-core keeps them, to put back. A press of the eraser is one step, however much it took
/// (BUG-05). Where the step keeps the strokes it added whole too, Redo does it again (#521 9, #533 9). On the score a step
/// of the filled bars is its `colouring` (v1.4 i-5) and of a label led to another place its `labels` (#1434), which the pen sends
/// reversed for Undo and as they are for Redo: one history for all the margin's «назад» takes back.
struct InkStep {
    var added: [String] = []
    var removed: [[String: Any]] = []
    /// The strokes it added, whole, for Redo (the score's and, since #533 9, a PDF's pages).
    var strokes: [[String: Any]] = []
    /// The highlights it changed (the bars filled, finding 31); none on a PDF's pages.
    var colouring = Recolouring()
    /// The labels a place led on the notes moved; nil for any other step, and on a PDF's pages.
    var labels: LabelStep?

    /// Whether the step added or took strokes, so its Undo and Redo make a call of the ink, whose last one draws.
    var changesInk: Bool { !added.isEmpty || !removed.isEmpty }

    /// Whether the step changed nothing: a press of the eraser that met no mark.
    var isEmpty: Bool { !changesInk && labels == nil && colouring.isEmpty }

    /// What the step did, in the musician's words.
    enum Kind: String, CaseIterable {
        case stroke, eraser, fill, label
    }

    var kind: Kind {
        if labels != nil { return .label }
        if !colouring.isEmpty { return .fill }
        return removed.isEmpty ? .stroke : .eraser
    }

    /// The strokes it took, by id.
    var taken: [String] { removed.compactMap { $0["id"] as? String } }

    /// Where on the notes it is, in ticks: the bar its first stroke is kept against, or where a label was led; nil on a PDF's pages.
    var tick: Double? {
        if let place = labels?.put.first ?? labels?.taken.first { return Double(place.onset) }
        return ((strokes.first ?? removed.first)?["bar"] as? NSNumber)?.doubleValue ?? colouring.reversed.taken.first?.onset ?? colouring.taken.first?.onset
    }

    /// The page of a PDF it is on: its first stroke's; nil on the notes.
    var page: Int? { ((strokes.first ?? removed.first)?["page"] as? NSNumber)?.intValue }

    /// Takes the step back through `change(call, request, draws)`: the strokes it added go, then the strokes it took come
    /// back, the answer drawn only at the last call, so a press of the eraser comes back whole at once.
    @MainActor
    func undo<Call>(remove: Call, add: Call, through change: (Call, [String: Any], Bool) async -> Void) async {
        if !added.isEmpty { await change(remove, ["ids": added], removed.isEmpty) }
        if !removed.isEmpty { await change(add, ["strokes": removed], true) }
    }

    /// Does the step again through `change(call, request, draws)`: the strokes it took go again, then the strokes it added
    /// come back, the answer drawn only at the last call.
    @MainActor
    func redo<Call>(remove: Call, add: Call, through change: (Call, [String: Any], Bool) async -> Void) async {
        if !taken.isEmpty { await change(remove, ["ids": taken], strokes.isEmpty) }
        if !strokes.isEmpty { await change(add, ["strokes": strokes], true) }
    }
}

/// The Pen's own history on the score (#521 9) and on a PDF's pages (#533 9): its steps for Undo and the steps undone for
/// Redo, apart from the selection's; on the score its fills' steps too (v1.4 i-5). A new step drops what Redo had; switching
/// tools keeps both. The score's is kept on the iPad while the piece is open (InkJournal).
struct InkHistory {
    /// How the history went on: a step made, one taken back or one done again.
    enum Move: String, CaseIterable {
        case made, back, again
    }

    private(set) var done: [InkStep] = []
    private(set) var undone: [InkStep] = []

    var canUndo: Bool { !done.isEmpty }
    var canRedo: Bool { !undone.isEmpty }

    mutating func record(_ step: InkStep) {
        done.append(step)
        undone.removeAll()
    }

    /// The last step, to take back; it waits for Redo.
    mutating func undo() -> InkStep? {
        guard let step = done.popLast() else { return nil }
        undone.append(step)
        return step
    }

    /// The step undone last, to do again.
    mutating func redo() -> InkStep? {
        guard let step = undone.popLast() else { return nil }
        done.append(step)
        return step
    }

    /// The steps that fit a piece with the strokes `present`, for a history kept apart from the piece's file, of which one may
    /// have been written and the other not: a step of which the piece shows nothing is left out, one taken back of which the
    /// piece still shows all is not taken back yet, and nothing is done again past one that no longer can be.
    func fitting(_ present: Set<String>) -> InkHistory {
        var fits = InkHistory()
        var done = done, undone = undone
        if let last = undone.last, last.changesInk, present.isSuperset(of: last.added), present.isDisjoint(with: last.taken) {
            done.append(undone.removeLast())
        }
        var strokes = present
        for step in done.reversed() where !step.isEmpty && strokes.isSuperset(of: step.added) && strokes.isDisjoint(with: step.taken) {
            fits.done.insert(step, at: 0)
            strokes = strokes.subtracting(step.added).union(step.taken)
        }
        strokes = present
        for step in undone.reversed() {
            guard !step.isEmpty, strokes.isDisjoint(with: step.added), strokes.isSuperset(of: step.taken) else { break }
            fits.undone.insert(step, at: 0)
            strokes = strokes.subtracting(step.taken).union(step.added)
        }
        return fits
    }
}
