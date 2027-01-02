import UIKit

/// The line of the chosen place that the eye holds on to as the view of the piece changes (behavior.ru.md, part 10, «Опора»; PolkaViewCrossing): of
/// the lines it is on, the first in view, by the bars of it there, and where they are seen in the window.
struct PolkaPlaceSeen: Equatable, Sendable {
    /// The ticks its bars begin at.
    let bars: Set<Double>
    let frame: CGRect

    /// Of the place `ticks` among all the `bars` of the piece; nil where none of it is whole in the `room`.
    static func first(of ticks: Range<Double>, among bars: [PolkaPieceBarFrame], in room: CGRect) -> PolkaPlaceSeen? {
        let bars = bars.sorted { $0.tick < $1.tick }
        let touched = bars.indices.filter { index in
            bars[index].tick < ticks.upperBound && (index + 1 == bars.count || bars[index + 1].tick > ticks.lowerBound)
        }.map { bars[$0] }
        let seen = touched.filter { room.contains($0.frame) }
        guard let first = seen.first else { return nil }
        let line = seen.filter { $0.line == first.line }
        return PolkaPlaceSeen(bars: Set(line.map(\.tick)), frame: line.dropFirst().reduce(first.frame) { $0.union($1.frame) })
    }

    /// What of it stands on one line with its first bar among `others`, those of the view it goes to; `bars` are those it was seen among. nil where
    /// that view has no such bar.
    func onOneLine(of others: [PolkaPieceBarFrame], among bars: [PolkaPieceBarFrame]) -> PolkaPlaceSeen? {
        guard let first = others.first(where: { $0.tick == self.bars.min() }) else { return nil }
        let together = self.bars.intersection(others.filter { $0.line == first.line }.map(\.tick))
        let frames = bars.filter { together.contains($0.tick) }.map(\.frame)
        return frames.first.map { PolkaPlaceSeen(bars: together, frame: frames.reduce($0) { $0.union($1) }) }
    }

    /// Where the same bars are among `bars` of another view; nil where they are not all whole in the `room` on one line.
    func frame(among bars: [PolkaPieceBarFrame], in room: CGRect) -> CGRect? {
        let mine = bars.filter { self.bars.contains($0.tick) }
        guard let first = mine.first, mine.count == self.bars.count, mine.allSatisfy({ $0.line == first.line && room.contains($0.frame) }) else { return nil }
        return mine.dropFirst().reduce(first.frame) { $0.union($1.frame) }
    }
}

/// The notes as they stand on the screen at the moment this is made, for where their bars are seen in the window: the page tells the
/// bars later, and the web view may have another room by then.
@MainActor
struct PolkaNotesStand {
    private let score: ScoreController
    private let zoom: CGFloat
    /// The top left corner of the document and the room of the notes, in the window.
    private let corner: CGPoint
    private let room: CGRect

    init(_ score: ScoreController) {
        let scroll = score.webView.scrollView
        self.score = score
        zoom = scroll.zoomScale
        corner = scroll.convert(CGPoint.zero, to: nil)
        room = scroll.convert(scroll.bounds, to: nil)
    }

    private var bars: [PolkaPieceBarFrame] {
        get async {
            await PolkaPieceBarFrame.drawn(in: score).map { $0.seen(scale: zoom, at: corner) }
        }
    }

    /// The chosen place, as the notes show it.
    func chosen() async -> PolkaPlaceSeen? {
        guard let place = score.selectionModel.selection.map({ $0.onset..<$0.end }) else { return nil }
        return await PolkaPlaceSeen.first(of: place, among: bars, in: room)
    }

    /// Where the notes of `score`, just brought to their place, have the `place` seen in another view.
    static func frame(of place: PolkaPlaceSeen, in score: ScoreController) async -> CGRect? {
        // The web view tells its scroll only with a frame after it.
        try? await Task.sleep(for: PolkaFrameMotion.frame * 2)
        let now = PolkaNotesStand(score)
        return await place.frame(among: now.bars, in: now.room)
    }
}

/// The draft's sheet as it stands on the screen at the moment this is made, for where its place is seen in the window: the page tells its
/// bars later, and the sheet may have left the screen by then.
@MainActor
struct PolkaDraftStand {
    private let draft: PolkaDraft
    private let room: CGRect

    init(_ draft: PolkaDraft) {
        let sheet = draft.sheet.view.webView
        self.draft = draft
        room = sheet.convert(sheet.bounds, to: nil)
    }

    /// The draft's place on the first line of the sheet's first row, as much of it as the notes of `score` have on one line, for that goes back to
    /// them; nil where the piece no longer has it.
    func place(goingTo score: ScoreController) async -> PolkaPlaceSeen? {
        guard let place = draft.from?.inPiece else { return nil }
        let bars = await bars(from: place.onset)
        let seen = PolkaPlaceSeen.first(of: Double(place.onset)..<Double(place.end), among: bars, in: room)
        return await seen?.onOneLine(of: PolkaPieceBarFrame.drawn(in: score), among: bars)
    }

    /// Where the sheet has the `place` seen in the notes.
    func frame(of place: PolkaPlaceSeen) async -> CGRect? {
        guard let mine = draft.from?.inPiece else { return nil }
        return await place.frame(among: bars(from: mine.onset), in: room)
    }

    /// The bars of the first row, which begins at the piece's `onset`, in the window.
    private func bars(from onset: Int) async -> [PolkaPieceBarFrame] {
        await draft.sheet.bars().map { $0.seen(at: room.origin, from: Double(onset)) }
    }
}

extension PolkaWholePicture {
    /// The bars as they are seen in the window; none while the picture is not on the screen.
    private var barsSeen: [PolkaPieceBarFrame] {
        guard let drawn, let sheet, drawn.size.width > 0 else { return [] }
        let fit = sheet.width / drawn.size.width
        return drawn.bars.bars.map { PolkaPieceBarFrame(tick: $0.tick, line: $0.line, frame: $0.frame).seen(scale: fit, at: sheet.origin) }
    }

    /// The place `ticks` as the whole piece shows it.
    func seen(_ ticks: Range<Double>) -> PolkaPlaceSeen? {
        PolkaPlaceSeen.first(of: ticks, among: barsSeen, in: room)
    }

    /// Where the whole piece has the `place` seen in the notes, once it is on the screen and has gone to the cursor's line.
    func frame(of place: PolkaPlaceSeen) async -> CGRect? {
        // The crossing waits no longer.
        let last = ContinuousClock.now + PolkaViewCrossing.notesPatience
        while sheet == nil, ContinuousClock.now < last { try? await Task.sleep(for: PolkaFrameMotion.frame) }
        try? await Task.sleep(for: PolkaFrameMotion.frame)
        return place.frame(among: barsSeen, in: room)
    }
}
